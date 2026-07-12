-- Catalog item promotions: an optional discounted price with an optional
-- active date window (null bound = open-ended). Enforced strictly-less-than
-- `price` at the DTO/service layer, not the DB. The order line's existing
-- `unitPriceSnapshot` already snapshots the charged price at placement time,
-- so the promo price flows through with no further schema change needed.

-- AlterTable
ALTER TABLE "CatalogItem" ADD COLUMN "promoPrice" DECIMAL(10,2),
ADD COLUMN "promoStartsAt" TIMESTAMP(3),
ADD COLUMN "promoEndsAt" TIMESTAMP(3);
