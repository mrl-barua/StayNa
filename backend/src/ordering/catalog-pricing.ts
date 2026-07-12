import { Prisma } from '@prisma/client';

export interface PricedCatalogItem {
  price: Prisma.Decimal;
  promoPrice: Prisma.Decimal | null;
  promoStartsAt: Date | null;
  promoEndsAt: Date | null;
}

/**
 * The price that should be charged right now: the promo price when one is
 * set and `now` falls inside its window (a null bound is open-ended on that
 * side), otherwise the regular price. Instant-based comparison — no Manila
 * calendar semantics needed since the window is a plain datetime, not a
 * calendar date.
 */
export function effectivePrice(
  item: PricedCatalogItem,
  now: Date = new Date(),
): Prisma.Decimal {
  if (item.promoPrice == null) return item.price;
  if (item.promoStartsAt && now < item.promoStartsAt) return item.price;
  if (item.promoEndsAt && now > item.promoEndsAt) return item.price;
  return item.promoPrice;
}

/** Attaches the computed `effectivePrice` so clients never duplicate window logic. */
export function withEffectivePrice<T extends PricedCatalogItem>(
  item: T,
): T & { effectivePrice: Prisma.Decimal } {
  return { ...item, effectivePrice: effectivePrice(item) };
}
