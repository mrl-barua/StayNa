import { Tier } from '@prisma/client';
import { tierCaps } from './tier-config';

/** Tiers ordered from smallest to largest allowance. */
export const TIER_ORDER: readonly Tier[] = [Tier.FREE, Tier.STANDARD, Tier.PRO];

/** Allowance rank of a tier (FREE = 0). */
export function tierRank(tier: Tier): number {
  return TIER_ORDER.indexOf(tier);
}

/** The larger-allowance of two tiers. */
export function higherTier(a: Tier, b: Tier): Tier {
  return tierRank(a) >= tierRank(b) ? a : b;
}

/** True when `to` is a strictly larger allowance than `from`. */
export function isUpgrade(from: Tier, to: Tier): boolean {
  return tierRank(to) > tierRank(from);
}

/** Whether a tier's caps cover the given usage (counts, not "+1"). */
export function tierCovers(
  tier: Tier,
  houseCount: number,
  maxRoomsPerHouse: number,
): boolean {
  const { houseCap, roomCap } = tierCaps(tier);
  const housesOk = houseCap === null || houseCount <= houseCap;
  const roomsOk = roomCap === null || maxRoomsPerHouse <= roomCap;
  return housesOk && roomsOk;
}

/**
 * Smallest tier whose caps cover the given usage. PRO is unlimited, so a
 * covering tier always exists.
 */
export function requiredTierFor(
  houseCount: number,
  maxRoomsPerHouse: number,
): Tier {
  return (
    TIER_ORDER.find((t) => tierCovers(t, houseCount, maxRoomsPerHouse)) ??
    Tier.PRO
  );
}
