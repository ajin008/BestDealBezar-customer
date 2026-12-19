// ============================================================
// HOOK — useOrderReturns
// Fetches and creates return requests for a single order
// ============================================================

"use client";

import { useState, useEffect, useCallback } from "react";
import { createClient } from "@/lib/supabase/client";
import type { ReturnRequestWithItems } from "@/types/database";

async function getAuthToken(): Promise<string | null> {
  const supabase = createClient();
  const {
    data: { session },
  } = await supabase.auth.getSession();
  return session?.access_token ?? null;
}

export interface CreateReturnInput {
  reason_type: string;
  reason: string;
  items: { order_item_id: string; quantity: number }[];
}

export function useOrderReturns(orderId: string) {
  const [returns, setReturns] = useState<ReturnRequestWithItems[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const fetchReturns = useCallback(async () => {
    if (!orderId) return;
    setIsLoading(true);
    setError(null);
    try {
      const token = await getAuthToken();
      if (!token) {
        setReturns([]);
        return;
      }
      const res = await fetch(
        `/api/returns?order_id=${encodeURIComponent(orderId)}`,
        { headers: { Authorization: `Bearer ${token}` } }
      );
      const json = await res.json();
      if (json.error) {
        setError(json.error);
      } else {
        setReturns(json.data ?? []);
      }
    } catch {
      setError("Failed to load returns");
    } finally {
      setIsLoading(false);
    }
  }, [orderId]);

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect
    fetchReturns();
  }, [fetchReturns]);

  async function submitReturn(
    input: CreateReturnInput
  ): Promise<{ error: string | null; data?: ReturnRequestWithItems }> {
    try {
      const token = await getAuthToken();
      if (!token) return { error: "Please sign in to request a return" };

      const res = await fetch("/api/returns", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({ order_id: orderId, ...input }),
      });
      const json = await res.json();
      if (json.error) return { error: json.error };

      await fetchReturns();
      return { error: null, data: json.data };
    } catch {
      return { error: "Failed to submit return request" };
    }
  }

  return {
    returns,
    isLoading,
    error,
    submitReturn,
    refetch: fetchReturns,
  };
}
