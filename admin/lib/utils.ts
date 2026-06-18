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
  return Number.isFinite(n) ? peso.format(n) : "₱0.00";
}
