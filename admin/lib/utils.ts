import { clsx, type ClassValue } from "clsx";
import { twMerge } from "tailwind-merge";

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

const peso = new Intl.NumberFormat("en-PH", {
  style: "currency",
  currency: "PHP",
  minimumFractionDigits: 2,
});

/** Format a money string/number (already 2-dp from the API) as ₱x,xxx.xx. */
export function formatPeso(amount: string | number): string {
  const n = typeof amount === "string" ? Number(amount) : amount;
  if (!Number.isFinite(n)) return "₱0.00";
  // Negative money reads "−₱680.00": a real minus sign (U+2212) before the peso sign.
  return (n < 0 ? "\u2212" : "") + peso.format(Math.abs(n));
}

/** Format an ISO date/timestamp for display, e.g. "Dec 31, 2026". */
export function formatDate(iso: string): string {
  return new Date(iso).toLocaleDateString(undefined, {
    year: "numeric",
    month: "short",
    day: "numeric",
  });
}
