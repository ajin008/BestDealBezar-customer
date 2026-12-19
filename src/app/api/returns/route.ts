// ============================================================
// API ROUTE — /api/returns
// GET  → list return requests for the logged-in customer
//        (optional ?order_id=<uuid>)
// POST → create a return request for a delivered order
//        (damaged / wrong / missing items, within 7 days)
// ============================================================

import { createServerClient } from "@/lib/supabase/server";
import {
  RETURN_WINDOW_DAYS,
  RETURN_REASON_LABELS,
  type ReturnReasonType,
} from "@/lib/constants";

const ALLOWED_REASONS = Object.keys(RETURN_REASON_LABELS) as ReturnReasonType[];

interface ReturnItemInput {
  order_item_id: string;
  quantity: number;
}

async function getAuthUser(request: Request) {
  const supabase = createServerClient();
  const authHeader = request.headers.get("authorization");
  const token = authHeader?.replace("Bearer ", "").trim();

  if (!token) return { user: null, supabase };

  const {
    data: { user },
  } = await supabase.auth.getUser(token);

  return { user, supabase };
}

// ── GET /api/returns ─────────────────────────────────────────
export async function GET(request: Request) {
  try {
    const { user, supabase } = await getAuthUser(request);

    if (!user || !user.email) {
      return Response.json(
        { data: null, error: "Unauthorized" },
        { status: 401 }
      );
    }

    const { searchParams } = new URL(request.url);
    const orderId = searchParams.get("order_id");

    if (orderId) {
      const { data: order, error: orderError } = await supabase
        .from("orders")
        .select("id, customer_email")
        .eq("id", orderId)
        .single();

      if (orderError || !order) {
        return Response.json(
          { data: null, error: "Order not found" },
          { status: 404 }
        );
      }

      if (
        !order.customer_email ||
        order.customer_email.toLowerCase() !== user.email.toLowerCase()
      ) {
        return Response.json(
          { data: null, error: "You can only view returns for your own orders" },
          { status: 403 }
        );
      }

      const { data, error } = await supabase
        .from("return_requests")
        .select("*, return_items(*)")
        .eq("order_id", orderId)
        .order("created_at", { ascending: false });

      if (error) {
        console.error("[returns] GET error:", error.message);
        return Response.json(
          { data: null, error: "Failed to fetch returns" },
          { status: 500 }
        );
      }

      return Response.json({ data: data ?? [], error: null });
    }

    const { data, error } = await supabase
      .from("return_requests")
      .select("*, return_items(*), order:orders(id, order_number, created_at)")
      .eq("customer_email", user.email)
      .order("created_at", { ascending: false });

    if (error) {
      console.error("[returns] GET all error:", error.message);
      return Response.json(
        { data: null, error: "Failed to fetch returns" },
        { status: 500 }
      );
    }

    return Response.json({ data: data ?? [], error: null });
  } catch (err) {
    console.error("[returns] GET unexpected error:", err);
    return Response.json(
      { data: null, error: "Internal server error" },
      { status: 500 }
    );
  }
}

// ── POST /api/returns ────────────────────────────────────────
export async function POST(request: Request) {
  try {
    const { user, supabase } = await getAuthUser(request);

    if (!user || !user.email) {
      return Response.json(
        { data: null, error: "Unauthorized" },
        { status: 401 }
      );
    }

    const body = await request.json();
    const { order_id, reason_type, reason, items } = body as {
      order_id?: string;
      reason_type?: string;
      reason?: string;
      items?: ReturnItemInput[];
    };

    if (!order_id) {
      return Response.json(
        { data: null, error: "Order ID is required" },
        { status: 400 }
      );
    }

    if (!reason_type || !ALLOWED_REASONS.includes(reason_type as ReturnReasonType)) {
      return Response.json(
        { data: null, error: "Please select a valid return reason" },
        { status: 400 }
      );
    }

    const trimmedReason = (reason ?? "").trim();
    if (trimmedReason.length < 5) {
      return Response.json(
        { data: null, error: "Please describe the issue (at least 5 characters)" },
        { status: 400 }
      );
    }

    if (!Array.isArray(items) || items.length === 0) {
      return Response.json(
        { data: null, error: "Select at least one item to return" },
        { status: 400 }
      );
    }

    // Fetch the order + its items
    const { data: order, error: orderError } = await supabase
      .from("orders")
      .select(
        `id, order_number, status, delivered_at, updated_at, customer_name,
         customer_email, subtotal,
         order_items(id, product_id, product_name, quantity, unit_price, total_price)`
      )
      .eq("id", order_id)
      .single();

    if (orderError || !order) {
      return Response.json(
        { data: null, error: "Order not found" },
        { status: 404 }
      );
    }

    if (
      !order.customer_email ||
      order.customer_email.toLowerCase() !== user.email.toLowerCase()
    ) {
      return Response.json(
        { data: null, error: "You can only request returns for your own orders" },
        { status: 403 }
      );
    }

    if (order.status !== "delivered") {
      return Response.json(
        {
          data: null,
          error: "Returns can only be requested for delivered orders",
        },
        { status: 400 }
      );
    }

    const deliveredAt = order.delivered_at ?? order.updated_at;
    const daysSinceDelivery =
      (Date.now() - new Date(deliveredAt).getTime()) / (1000 * 60 * 60 * 24);

    if (daysSinceDelivery > RETURN_WINDOW_DAYS) {
      return Response.json(
        {
          data: null,
          error: `The ${RETURN_WINDOW_DAYS}-day return window for this order has passed`,
        },
        { status: 400 }
      );
    }

    // Already claimed quantities (active or refunded returns)
    const { data: existingRequests } = await supabase
      .from("return_requests")
      .select("id")
      .eq("order_id", order_id)
      .in("status", ["requested", "approved", "refunded"]);

    const claimedByItem = new Map<string, number>();

    if (existingRequests && existingRequests.length > 0) {
      const requestIds = existingRequests.map((r: { id: string }) => r.id);
      const { data: existingItems } = await supabase
        .from("return_items")
        .select("order_item_id, quantity")
        .in("return_request_id", requestIds);

      for (const row of existingItems ?? []) {
        claimedByItem.set(
          row.order_item_id,
          (claimedByItem.get(row.order_item_id) ?? 0) + row.quantity
        );
      }
    }

    const orderItems = (order.order_items ?? []) as Array<{
      id: string;
      product_id: string;
      product_name: string;
      quantity: number;
      unit_price: number;
    }>;

    const orderItemMap = new Map(orderItems.map((i) => [i.id, i]));

    // Validate requested items + quantities
    const quantityByItem = new Map<string, number>();
    for (const item of items) {
      const qty = Number(item.quantity);
      if (!item.order_item_id || !Number.isInteger(qty) || qty <= 0) {
        return Response.json(
          { data: null, error: "Invalid item quantity" },
          { status: 400 }
        );
      }
      quantityByItem.set(
        item.order_item_id,
        (quantityByItem.get(item.order_item_id) ?? 0) + qty
      );
    }

    const returnItemRows: Array<{
      order_item_id: string;
      product_id: string;
      product_name: string;
      quantity: number;
      unit_price: number;
      refund_amount: number;
    }> = [];

    let refundAmount = 0;

    for (const [orderItemId, qty] of quantityByItem.entries()) {
      const orderItem = orderItemMap.get(orderItemId);
      if (!orderItem) {
        return Response.json(
          { data: null, error: "One or more items do not belong to this order" },
          { status: 400 }
        );
      }

      const alreadyClaimed = claimedByItem.get(orderItemId) ?? 0;
      const returnable = orderItem.quantity - alreadyClaimed;

      if (qty > returnable) {
        return Response.json(
          {
            data: null,
            error:
              returnable <= 0
                ? `"${orderItem.product_name}" has already been returned`
                : `You can return at most ${returnable} of "${orderItem.product_name}"`,
          },
          { status: 400 }
        );
      }

      const lineRefund = Math.round(orderItem.unit_price * qty * 100) / 100;
      refundAmount += lineRefund;

      returnItemRows.push({
        order_item_id: orderItemId,
        product_id: orderItem.product_id,
        product_name: orderItem.product_name,
        quantity: qty,
        unit_price: orderItem.unit_price,
        refund_amount: lineRefund,
      });
    }

    refundAmount = Math.round(refundAmount * 100) / 100;

    // Create return request
    const { data: returnRequest, error: requestError } = await supabase
      .from("return_requests")
      .insert({
        order_id,
        customer_email: user.email,
        customer_name: order.customer_name,
        reason_type,
        reason: trimmedReason,
        status: "requested",
        refund_amount: refundAmount,
      })
      .select()
      .single();

    if (requestError || !returnRequest) {
      console.error("[returns] POST create error:", requestError?.message);
      return Response.json(
        { data: null, error: "Failed to submit return request" },
        { status: 500 }
      );
    }

    // Create return items
    const { error: itemsError } = await supabase.from("return_items").insert(
      returnItemRows.map((item) => ({
        ...item,
        return_request_id: returnRequest.id,
      }))
    );

    if (itemsError) {
      console.error("[returns] POST items error:", itemsError.message);
      // Roll back the parent request
      await supabase.from("return_requests").delete().eq("id", returnRequest.id);
      return Response.json(
        { data: null, error: "Failed to save return items" },
        { status: 500 }
      );
    }

    const { data: created } = await supabase
      .from("return_requests")
      .select("*, return_items(*)")
      .eq("id", returnRequest.id)
      .single();

    return Response.json(
      { data: created ?? returnRequest, error: null },
      { status: 201 }
    );
  } catch (err) {
    console.error("[returns] POST unexpected error:", err);
    return Response.json(
      { data: null, error: "Internal server error" },
      { status: 500 }
    );
  }
}
