import { Tier } from '@prisma/client';
import {
  higherTier,
  isUpgrade,
  requiredTierFor,
  tierCovers,
  tierRank,
} from './tier-sizing';

describe('tierRank / higherTier / isUpgrade', () => {
  it('ranks FREE < STANDARD < PRO', () => {
    expect(tierRank(Tier.FREE)).toBeLessThan(tierRank(Tier.STANDARD));
    expect(tierRank(Tier.STANDARD)).toBeLessThan(tierRank(Tier.PRO));
  });

  it('higherTier returns the larger allowance', () => {
    expect(higherTier(Tier.FREE, Tier.PRO)).toBe(Tier.PRO);
    expect(higherTier(Tier.STANDARD, Tier.FREE)).toBe(Tier.STANDARD);
    expect(higherTier(Tier.PRO, Tier.PRO)).toBe(Tier.PRO);
  });

  it('isUpgrade is strict (same tier is not an upgrade)', () => {
    expect(isUpgrade(Tier.FREE, Tier.STANDARD)).toBe(true);
    expect(isUpgrade(Tier.STANDARD, Tier.STANDARD)).toBe(false);
    expect(isUpgrade(Tier.PRO, Tier.FREE)).toBe(false);
  });
});

describe('tierCovers', () => {
  it('FREE covers 1 house / 5 rooms but not more', () => {
    expect(tierCovers(Tier.FREE, 1, 5)).toBe(true);
    expect(tierCovers(Tier.FREE, 2, 5)).toBe(false);
    expect(tierCovers(Tier.FREE, 1, 6)).toBe(false);
  });

  it('STANDARD covers 5 houses with unlimited rooms', () => {
    expect(tierCovers(Tier.STANDARD, 5, 999)).toBe(true);
    expect(tierCovers(Tier.STANDARD, 6, 1)).toBe(false);
  });

  it('PRO covers anything', () => {
    expect(tierCovers(Tier.PRO, 1000, 1000)).toBe(true);
  });
});

describe('requiredTierFor', () => {
  it('picks the smallest covering tier', () => {
    expect(requiredTierFor(1, 5)).toBe(Tier.FREE);
    expect(requiredTierFor(1, 6)).toBe(Tier.STANDARD); // rooms over FREE cap
    expect(requiredTierFor(3, 2)).toBe(Tier.STANDARD); // houses over FREE cap
    expect(requiredTierFor(6, 1)).toBe(Tier.PRO); // houses over STANDARD cap
  });

  it('returns FREE for an owner with no usage', () => {
    expect(requiredTierFor(0, 0)).toBe(Tier.FREE);
  });
});
