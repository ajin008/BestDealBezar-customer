// ============================================================
// COMPONENT — OrderSuccessCelebration
// Lightweight CSS-only confetti burst shown when an order is placed
// successfully (/orders/[id]?success=true). Auto-removes itself.
// ============================================================

"use client";

import { useEffect, useState } from "react";
import type { CSSProperties } from "react";

const COLORS = [
  "#2a66f4",
  "#10b981",
  "#f59e0b",
  "#ef4444",
  "#8b5cf6",
  "#06b6d4",
  "#061b49",
];

const PIECES = Array.from({ length: 36 }, (_, i) => ({
  left: (i * 37 + 11) % 100,
  delay: ((i * 17) % 65) / 100,
  duration: 2 + ((i * 13) % 90) / 100,
  driftX: ((i * 29) % 180) - 90,
  rotation: 360 + ((i * 53) % 720),
  size: 6 + (i % 4) * 2,
  color: COLORS[i % COLORS.length],
  round: i % 3 === 0,
}));

export default function OrderSuccessCelebration() {
  const [visible, setVisible] = useState(true);

  useEffect(() => {
    const timer = setTimeout(() => setVisible(false), 3400);
    return () => clearTimeout(timer);
  }, []);

  if (!visible) return null;

  return (
    <div
      aria-hidden="true"
      className="pointer-events-none fixed inset-0 z-[70] overflow-hidden"
    >
      {PIECES.map((piece, index) => (
        <span
          key={index}
          className="bdb-confetti-piece"
          style={
            {
              left: `${piece.left}%`,
              width: piece.round ? piece.size : piece.size * 0.55,
              height: piece.size,
              backgroundColor: piece.color,
              borderRadius: piece.round ? "9999px" : "2px",
              "--bdb-x": `${piece.driftX}px`,
              "--bdb-r": `${piece.rotation}deg`,
              "--bdb-delay": `${piece.delay}s`,
              "--bdb-dur": `${piece.duration}s`,
            } as CSSProperties
          }
        />
      ))}
    </div>
  );
}
