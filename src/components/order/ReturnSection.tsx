// ============================================================
// COMPONENT — ReturnSection
// Shown on order detail page (delivered orders / existing returns)
// Allows customer to request a return for damaged / wrong / missing
// items within 7 days of delivery, and tracks return status.
// ============================================================

"use client";

import { useMemo, useState } from "react";
import {
  AlertCircle,
  CheckCircle,
  Clock,
  Minus,
  Package,
  Plus,
  RotateCcw,
  Truck,
  XCircle,
} from "lucide-react";
import { useOrderReturns } from "@/hooks/useReturns";
import { formatPrice, formatDateTime } from "@/lib/utils";
import {
  RETURN_WINDOW_DAYS,
  RETURN_REASON_LABELS,
  RETURN_STATUS_LABELS,
  type ReturnReasonType,
  type ReturnStatus,
} from "@/lib/constants";
import type { OrderWithItems, ReturnRequestWithItems } from "@/types/database";

const REASON_OPTIONS = Object.entries(RETURN_REASON_LABELS) as [
  ReturnReasonType,
  string
][];

const STATUS_STYLES: Record<
  ReturnStatus,
  { bg: string; color: string; border: string }
> = {
  requested: { bg: "#fffbe6", color: "#b45309", border: "#fde68a" },
  approved: { bg: "#eff6ff", color: "#1d4ed8", border: "#bfdbfe" },
  rejected: { bg: "#fef2f2", color: "#b91c1c", border: "#fecaca" },
  refunded: { bg: "#f0fdf4", color: "#15803d", border: "#bbf7d0" },
};

function StatusIcon({ status }: { status: ReturnStatus }) {
  if (status === "rejected") return <XCircle size={14} />;
  if (status === "refunded") return <CheckCircle size={14} />;
  if (status === "approved") return <Truck size={14} />;
  return <Clock size={14} />;
}

function ReturnCard({ ret }: { ret: ReturnRequestWithItems }) {
  const style = STATUS_STYLES[ret.status];
  return (
    <div
      className="rounded-xl p-3"
      style={{ border: `1.5px solid ${style.border}`, backgroundColor: "#fff" }}
    >
      <div className="flex items-center justify-between gap-2 mb-2">
        <span
          className="inline-flex items-center gap-1 text-[10px] font-black px-2 py-1 rounded-full"
          style={{ backgroundColor: style.bg, color: style.color }}
        >
          <StatusIcon status={ret.status} />
          {RETURN_STATUS_LABELS[ret.status]}
        </span>
        <span className="text-[10px] text-gray-400">
          {formatDateTime(ret.created_at)}
        </span>
      </div>

      <p className="text-[11px] font-semibold" style={{ color: "var(--color-navy)" }}>
        {RETURN_REASON_LABELS[ret.reason_type]}
      </p>
      <p className="text-[11px] text-gray-500 mt-0.5 leading-relaxed">
        {ret.reason}
      </p>

      <div className="mt-2 pt-2 border-t flex flex-col gap-1" style={{ borderColor: "#f1f5f9" }}>
        {ret.return_items?.map((item) => (
          <div key={item.id} className="flex justify-between text-[11px]">
            <span className="text-gray-600">
              {item.product_name} × {item.quantity}
            </span>
            <span className="font-semibold" style={{ color: "var(--color-navy)" }}>
              {formatPrice(item.refund_amount)}
            </span>
          </div>
        ))}
        <div className="flex justify-between text-xs font-black pt-1">
          <span style={{ color: "var(--color-navy)" }}>Refund amount</span>
          <span style={{ color: style.color }}>{formatPrice(ret.refund_amount)}</span>
        </div>
      </div>

      {ret.admin_note && (
        <p className="mt-2 text-[10px] text-gray-500 leading-relaxed">
          <span className="font-bold text-gray-600">Note from store: </span>
          {ret.admin_note}
        </p>
      )}
      {ret.status === "refunded" && ret.refunded_at && (
        <p className="mt-1 text-[10px] text-green-700">
          Refund marked completed on {formatDateTime(ret.refunded_at)}
        </p>
      )}
      {ret.status === "requested" && (
        <p className="mt-1 text-[10px] text-gray-400">
          We&apos;ll review your request and update you here.
        </p>
      )}
    </div>
  );
}

export default function ReturnSection({ order }: { order: OrderWithItems }) {
  const { returns, isLoading, error, submitReturn } = useOrderReturns(order.id);

  const [showForm, setShowForm] = useState(false);
  const [reasonType, setReasonType] = useState<ReturnReasonType>("damaged");
  const [reasonText, setReasonText] = useState("");
  const [quantities, setQuantities] = useState<Record<string, number>>({});
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [formError, setFormError] = useState<string | null>(null);
  const [successMessage, setSuccessMessage] = useState<string | null>(null);
  const [renderedAt] = useState(() => Date.now());

  const deliveredAt = order.delivered_at ?? order.updated_at;
  const withinWindow =
    order.status === "delivered" &&
    !!deliveredAt &&
    (renderedAt - new Date(deliveredAt).getTime()) / (1000 * 60 * 60 * 24) <=
      RETURN_WINDOW_DAYS;

  // Quantities already claimed in non-rejected returns
  const claimedByItem = useMemo(() => {
    const map: Record<string, number> = {};
    for (const ret of returns) {
      if (ret.status === "rejected") continue;
      for (const item of ret.return_items ?? []) {
        map[item.order_item_id] = (map[item.order_item_id] ?? 0) + item.quantity;
      }
    }
    return map;
  }, [returns]);

  const hasActiveReturn = returns.some(
    (r) => r.status === "requested" || r.status === "approved"
  );

  const returnableItems = order.order_items
    .map((item) => ({
      item,
      returnable: item.quantity - (claimedByItem[item.id] ?? 0),
    }))
    .filter(({ returnable }) => returnable > 0);

  const canRequestReturn =
    withinWindow && !hasActiveReturn && returnableItems.length > 0;

  const selectedItems = order.order_items
    .map((item) => ({
      order_item_id: item.id,
      quantity: quantities[item.id] ?? 0,
      unit_price: item.unit_price,
      product_name: item.product_name,
    }))
    .filter((i) => i.quantity > 0);

  const estimatedRefund = selectedItems.reduce(
    (sum, i) => sum + i.unit_price * i.quantity,
    0
  );

  function changeQty(orderItemId: string, delta: number, max: number) {
    setFormError(null);
    setQuantities((prev) => {
      const next = Math.max(0, Math.min(max, (prev[orderItemId] ?? 0) + delta));
      return { ...prev, [orderItemId]: next };
    });
  }

  function resetForm() {
    setShowForm(false);
    setReasonType("damaged");
    setReasonText("");
    setQuantities({});
    setFormError(null);
  }

  async function handleSubmit() {
    setFormError(null);
    if (selectedItems.length === 0) {
      setFormError("Select at least one item and quantity to return");
      return;
    }
    if (reasonText.trim().length < 5) {
      setFormError("Please describe the issue (at least 5 characters)");
      return;
    }

    setIsSubmitting(true);
    const result = await submitReturn({
      reason_type: reasonType,
      reason: reasonText,
      items: selectedItems.map((i) => ({
        order_item_id: i.order_item_id,
        quantity: i.quantity,
      })),
    });
    setIsSubmitting(false);

    if (result.error) {
      setFormError(result.error);
      return;
    }

    resetForm();
    setSuccessMessage(
      "Return request submitted! We'll review it and update you here."
    );
  }

  // Show nothing for non-delivered orders with no returns
  if (order.status !== "delivered" && returns.length === 0) return null;

  return (
    <div
      className="bg-white rounded-2xl p-4"
      style={{ border: "1.5px solid #e8ecef" }}
    >
      <div className="flex items-center justify-between gap-2 mb-3">
        <h2
          className="text-sm font-black flex items-center gap-2"
          style={{ color: "var(--color-navy)" }}
        >
          <RotateCcw size={14} style={{ color: "var(--color-brand)" }} />
          Returns &amp; Refunds
        </h2>
        {canRequestReturn && !showForm && (
          <button
            onClick={() => {
              setShowForm(true);
              setSuccessMessage(null);
            }}
            className="text-[11px] font-bold px-3 py-1.5 rounded-lg text-white"
            style={{ backgroundColor: "var(--color-brand)" }}
          >
            Request Return
          </button>
        )}
      </div>

      <p className="text-[11px] text-gray-400 leading-relaxed mb-3">
        Damaged, wrong, or missing items can be returned within{" "}
        {RETURN_WINDOW_DAYS} days of delivery. Refunds cover the item value only
        (delivery fee is non-refundable).
      </p>

      {successMessage && (
        <div className="flex items-start gap-2 p-3 rounded-xl bg-green-50 mb-3">
          <CheckCircle size={14} className="text-green-600 flex-shrink-0 mt-0.5" />
          <p className="text-[11px] text-green-700 font-medium">{successMessage}</p>
        </div>
      )}

      {error && (
        <div className="flex items-start gap-2 p-3 rounded-xl bg-red-50 mb-3">
          <AlertCircle size={14} className="text-red-500 flex-shrink-0 mt-0.5" />
          <p className="text-[11px] text-red-600">{error}</p>
        </div>
      )}

      {/* Existing return requests */}
      {!isLoading && returns.length > 0 && (
        <div className="flex flex-col gap-2 mb-3">
          {returns.map((ret) => (
            <ReturnCard key={ret.id} ret={ret} />
          ))}
        </div>
      )}

      {order.status === "delivered" && !withinWindow && (
        <p className="text-[11px] text-gray-400 mb-2">
          The {RETURN_WINDOW_DAYS}-day return window for this order has passed.
        </p>
      )}

      {withinWindow && hasActiveReturn && (
        <p className="text-[11px] text-amber-600 font-medium mb-2">
          You have an active return request for this order.
        </p>
      )}

      {/* Return request form */}
      {showForm && canRequestReturn && (
        <div
          className="rounded-xl p-3 flex flex-col gap-3"
          style={{ border: "1.5px solid #e8ecef", backgroundColor: "#fbfcfe" }}
        >
          {/* Reason type */}
          <div>
            <p className="text-[11px] font-bold mb-1.5" style={{ color: "var(--color-navy)" }}>
              What went wrong?
            </p>
            <div className="flex flex-col gap-1.5">
              {REASON_OPTIONS.map(([value, label]) => (
                <button
                  key={value}
                  type="button"
                  onClick={() => setReasonType(value)}
                  className="text-left px-3 py-2 rounded-lg text-[11px] font-semibold transition-all"
                  style={
                    reasonType === value
                      ? {
                          backgroundColor: "var(--color-brand-50)",
                          border: "1.5px solid var(--color-brand)",
                          color: "var(--color-brand)",
                        }
                      : { backgroundColor: "#fff", border: "1.5px solid #e8ecef", color: "#555" }
                  }
                >
                  {label}
                </button>
              ))}
            </div>
          </div>

          {/* Items */}
          <div>
            <p className="text-[11px] font-bold mb-1.5" style={{ color: "var(--color-navy)" }}>
              Items to return
            </p>
            <div className="flex flex-col gap-2">
              {returnableItems.map(({ item, returnable }) => {
                const qty = quantities[item.id] ?? 0;
                return (
                  <div
                    key={item.id}
                    className="rounded-lg bg-white p-2.5 flex items-center gap-2"
                    style={{
                      border:
                        qty > 0
                          ? "1.5px solid var(--color-brand)"
                          : "1.5px solid #e8ecef",
                    }}
                  >
                    <div className="flex-1 min-w-0">
                      <p
                        className="text-[11px] font-semibold truncate"
                        style={{ color: "var(--color-navy)" }}
                      >
                        {item.product_name}
                      </p>
                      <p className="text-[10px] text-gray-400">
                        {formatPrice(item.unit_price)} · ordered {item.quantity}
                        {returnable < item.quantity ? ` · ${returnable} returnable` : ""}
                      </p>
                    </div>
                    <div className="flex items-center gap-1.5 flex-shrink-0">
                      <button
                        type="button"
                        onClick={() => changeQty(item.id, -1, returnable)}
                        disabled={qty === 0}
                        className="h-6 w-6 rounded-md flex items-center justify-center disabled:opacity-40"
                        style={{ border: "1.5px solid #e8ecef", backgroundColor: "#fff" }}
                      >
                        <Minus size={11} />
                      </button>
                      <span className="w-4 text-center text-xs font-black" style={{ color: "var(--color-navy)" }}>
                        {qty}
                      </span>
                      <button
                        type="button"
                        onClick={() => changeQty(item.id, 1, returnable)}
                        disabled={qty >= returnable}
                        className="h-6 w-6 rounded-md flex items-center justify-center disabled:opacity-40"
                        style={{ border: "1.5px solid #e8ecef", backgroundColor: "#fff" }}
                      >
                        <Plus size={11} />
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>

          {/* Description */}
          <div>
            <p className="text-[11px] font-bold mb-1.5" style={{ color: "var(--color-navy)" }}>
              Describe the issue
            </p>
            <textarea
              value={reasonText}
              onChange={(e) => setReasonText(e.target.value)}
              rows={3}
              maxLength={500}
              placeholder="e.g. The packet was torn and contents spilled..."
              className="w-full rounded-lg px-3 py-2 text-[11px] outline-none resize-none bg-white"
              style={{ border: "1.5px solid #e8ecef", color: "var(--color-navy)" }}
            />
          </div>

          {formError && (
            <div className="flex items-start gap-2 p-2.5 rounded-lg bg-red-50">
              <AlertCircle size={13} className="text-red-500 flex-shrink-0 mt-0.5" />
              <p className="text-[11px] text-red-600">{formError}</p>
            </div>
          )}

          {selectedItems.length > 0 && (
            <div className="flex justify-between text-xs font-black">
              <span style={{ color: "var(--color-navy)" }}>Estimated refund</span>
              <span style={{ color: "var(--color-brand)" }}>
                {formatPrice(estimatedRefund)}
              </span>
            </div>
          )}

          <div className="flex gap-2">
            <button
              type="button"
              onClick={resetForm}
              disabled={isSubmitting}
              className="flex-1 h-10 rounded-xl text-xs font-bold"
              style={{ backgroundColor: "#f1f5f9", color: "#555" }}
            >
              Cancel
            </button>
            <button
              type="button"
              onClick={handleSubmit}
              disabled={isSubmitting || selectedItems.length === 0}
              className="flex-1 h-10 rounded-xl text-xs font-bold text-white disabled:opacity-50"
              style={{ backgroundColor: "var(--color-brand)" }}
            >
              {isSubmitting ? "Submitting..." : "Submit Return Request"}
            </button>
          </div>
        </div>
      )}

      {/* Delivered but nothing returnable and no prior returns */}
      {order.status === "delivered" &&
        withinWindow &&
        !hasActiveReturn &&
        returnableItems.length === 0 &&
        returns.length === 0 && (
          <div className="flex items-center gap-2 text-[11px] text-gray-400">
            <Package size={13} />
            All items in this order have already been returned.
          </div>
        )}
    </div>
  );
}
