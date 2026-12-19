// ============================================================
// COMPONENT — CartToast
// Global animated toast shown whenever a product is added to cart.
// Listens for the "bdb:cart-added" event dispatched by cartStore.
// ============================================================

"use client";

import { useEffect, useRef, useState } from "react";
import Image from "next/image";
import { CheckCircle2, ShoppingBag } from "lucide-react";

interface ToastData {
  key: number;
  name: string;
  imageUrl: string | null;
  incremented: boolean;
}

interface CartAddedDetail {
  name?: string;
  image_url?: string | null;
  incremented?: boolean;
}

export default function CartToast() {
  const [toast, setToast] = useState<ToastData | null>(null);
  const timerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const keyRef = useRef(0);

  useEffect(() => {
    function handleCartAdded(event: Event) {
      const detail = (event as CustomEvent<CartAddedDetail>).detail ?? {};
      keyRef.current += 1;

      setToast({
        key: keyRef.current,
        name: detail.name ?? "Item",
        imageUrl: detail.image_url ?? null,
        incremented: !!detail.incremented,
      });

      if (timerRef.current) clearTimeout(timerRef.current);
      timerRef.current = setTimeout(() => setToast(null), 2350);
    }

    window.addEventListener("bdb:cart-added", handleCartAdded);
    return () => {
      window.removeEventListener("bdb:cart-added", handleCartAdded);
      if (timerRef.current) clearTimeout(timerRef.current);
    };
  }, []);

  return (
    <div
      aria-live="polite"
      aria-atomic="true"
      className="pointer-events-none fixed inset-x-0 bottom-[calc(5.5rem+env(safe-area-inset-bottom))] md:bottom-6 z-[60] flex justify-center px-4"
    >
      {toast && (
        <div
          key={toast.key}
          className="bdb-toast-anim flex items-center gap-3 w-full max-w-sm rounded-2xl bg-[#061b49] text-white px-3.5 py-3 shadow-[0_18px_45px_-12px_rgba(6,27,73,0.55)] border border-white/10"
        >
          {/* Thumbnail / icon */}
          <div className="relative h-11 w-11 rounded-xl overflow-hidden bg-white/10 flex items-center justify-center flex-shrink-0">
            {toast.imageUrl ? (
              <Image
                src={toast.imageUrl}
                alt=""
                width={44}
                height={44}
                className="h-full w-full object-cover"
              />
            ) : (
              <ShoppingBag size={18} className="text-white/80" />
            )}
            <span className="absolute -bottom-1 -right-1 h-5 w-5 rounded-full bg-emerald-500 flex items-center justify-center ring-2 ring-[#061b49]">
              <CheckCircle2 size={12} strokeWidth={3} />
            </span>
          </div>

          {/* Text */}
          <div className="min-w-0 flex-1">
            <p className="text-xs font-bold leading-tight truncate">
              {toast.name}
            </p>
            <p className="text-[11px] font-semibold text-emerald-300 mt-0.5 flex items-center gap-1">
              {toast.incremented
                ? "Quantity updated in cart"
                : "Added to your cart"}
              <span aria-hidden="true">✨</span>
            </p>
          </div>

          {/* +1 / added badge */}
          <span className="bdb-pop flex-shrink-0 rounded-full bg-white/10 px-2.5 py-1 text-[11px] font-black text-white">
            {toast.incremented ? "+1" : "Added"}
          </span>
        </div>
      )}
    </div>
  );
}
