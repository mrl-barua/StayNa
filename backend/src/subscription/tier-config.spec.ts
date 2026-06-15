import { Tier } from '@prisma/client';
import {
  TIER_CAPS,
  tierCaps,
  canAddWithinCap,
  isOverCap,
} from './tier-config';

describe('TIER_CAPS', () => {
  it('FREE has houseCap=1 and roomCap=5', () => {
    expect(TIER_CAPS[Tier.FREE]).toEqual({ houseCap: 1, roomCap: 5 });
  });

  it('STANDARD has houseCap=5 and unlimited roomCap', () => {
    expect(TIER_CAPS[Tier.STANDARD]).toEqual({ houseCap: 5, roomCap: null });
  });

  it('PRO has unlimited houseCap and unlimited roomCap', () => {
    expect(TIER_CAPS[Tier.PRO]).toEqual({ houseCap: null, roomCap: null });
  });
});

describe('tierCaps()', () => {
  it('returns the correct caps for FREE', () => {
    expect(tierCaps(Tier.FREE)).toEqual({ houseCap: 1, roomCap: 5 });
  });

  it('returns the correct caps for STANDARD', () => {
    expect(tierCaps(Tier.STANDARD)).toEqual({ houseCap: 5, roomCap: null });
  });

  it('returns the correct caps for PRO', () => {
    expect(tierCaps(Tier.PRO)).toEqual({ houseCap: null, roomCap: null });
  });
});

describe('canAddWithinCap()', () => {
  it('returns true when activeCount is below cap', () => {
    expect(canAddWithinCap(3, 5)).toBe(true);
  });

  it('returns false when activeCount equals cap (no room to add)', () => {
    expect(canAddWithinCap(5, 5)).toBe(false);
  });

  it('returns false when activeCount exceeds cap', () => {
    expect(canAddWithinCap(6, 5)).toBe(false);
  });

  it('returns true for unlimited cap (null)', () => {
    expect(canAddWithinCap(9999, null)).toBe(true);
  });

  it('returns true when activeCount is 0 and cap is 1', () => {
    expect(canAddWithinCap(0, 1)).toBe(true);
  });
});

describe('isOverCap()', () => {
  it('returns false when activeCount is below cap', () => {
    expect(isOverCap(3, 5)).toBe(false);
  });

  it('returns false when activeCount equals cap (at-limit, not over)', () => {
    expect(isOverCap(5, 5)).toBe(false);
  });

  it('returns true when activeCount exceeds cap by 1', () => {
    expect(isOverCap(6, 5)).toBe(true);
  });

  it('returns false for unlimited cap (null)', () => {
    expect(isOverCap(9999, null)).toBe(false);
  });

  it('returns true when activeCount is cap+1 (boundary)', () => {
    expect(isOverCap(2, 1)).toBe(true);
  });
});
