import type { Owner, Tier } from "@/lib/types";

export const TIER_LABEL: Record<Tier, string> = {
  FREE: "Free",
  STANDARD: "Standard",
  PRO: "Pro",
};

/** Monthly price, for the upsell context shown to admins. */
export const TIER_PRICE: Record<Tier, string> = {
  FREE: "₱0",
  STANDARD: "₱99",
  PRO: "₱299",
};

export function tierBadgeVariant(
  tier: Tier,
): "default" | "success" | "outline" {
  if (tier === "PRO") return "success";
  if (tier === "STANDARD") return "default";
  return "outline";
}

/** Today as YYYY-MM-DD in the admin's locale — for lexicographic date compare. */
function todayYmd(): string {
  const now = new Date();
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, "0");
  const d = String(now.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

/**
 * Mirror of the backend rule: a paid-tier owner is overdue when their
 * paid-through is missing or before today. FREE owners owe nothing.
 */
export function isOverdue(owner: Owner): boolean {
  if (owner.tier === "FREE") return false;
  return owner.tierPaidThru === null || owner.tierPaidThru < todayYmd();
}
