import { Tier } from '@prisma/client';

export interface TierCaps {
  houseCap: number | null;
  roomCap: number | null;
}

export const TIER_CAPS: Record<Tier, TierCaps> = {
  [Tier.FREE]:     { houseCap: 1,    roomCap: 5    },
  [Tier.STANDARD]: { houseCap: 5,    roomCap: null },
  [Tier.PRO]:      { houseCap: null, roomCap: null },
};

// Accessor seam: callers use tierCaps() so they're isolated from the backing store if caps ever become per-owner/DB-backed.
export function tierCaps(tier: Tier): TierCaps {
  return TIER_CAPS[tier];
}

/**
 * Returns true when there is still room to add one more item.
 * cap === null means unlimited.
 */
export function canAddWithinCap(activeCount: number, cap: number | null): boolean {
  return cap === null || activeCount < cap;
}

/**
 * Returns true when activeCount has exceeded the cap (over-limit).
 * cap === null means unlimited — never over-cap.
 */
export function isOverCap(activeCount: number, cap: number | null): boolean {
  return cap !== null && activeCount > cap;
}
