import type { Owner, Tier } from "@/lib/types";

export const TIER_LABEL: Record<Tier, string> = {
  FREE: "Free",
  STANDARD: "Standard",
  PRO: "Pro",
};

/** Allowance order, smallest to largest — mirrors the backend's tier-sizing.ts. */
const TIER_ORDER: Tier[] = ["FREE", "STANDARD", "PRO"];

/** Allowance rank of a tier (FREE = 0), for upgrade/downgrade comparisons. */
export function tierRank(tier: Tier): number {
  return TIER_ORDER.indexOf(tier);
}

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

/**
 * Today's calendar date in Asia/Manila as YYYY-MM-DD, matching the backend's
 * timezone (UTC+8, no DST) — for lexicographic date compare. Using the
 * admin's local date would drift by a day for admins outside PH.
 */
function manilaTodayYmd(): string {
  return new Date(Date.now() + 8 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

/**
 * Mirror of the backend rule: a paid-tier owner is overdue when their
 * paid-through is missing or before today (Asia/Manila). FREE owners owe
 * nothing.
 */
export function isOverdue(owner: Owner): boolean {
  if (owner.tier === "FREE") return false;
  if (owner.tierPaidThru === null) return true;
  return owner.tierPaidThru.slice(0, 10) < manilaTodayYmd();
}

/**
 * Normalize an owner as parsed from the API: `tierPaidThru` arrives as a full
 * ISO timestamp; the UI works with plain YYYY-MM-DD (display + the date
 * input). Apply at every fetch boundary that yields owners.
 */
export function normalizeOwner<T extends Owner>(owner: T): T {
  return {
    ...owner,
    tierPaidThru: owner.tierPaidThru ? owner.tierPaidThru.slice(0, 10) : null,
  };
}
