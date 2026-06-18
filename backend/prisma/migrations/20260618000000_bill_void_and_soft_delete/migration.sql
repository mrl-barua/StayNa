-- AlterTable: soft-void columns for the bill correction/void path.
ALTER TABLE "Bill" ADD COLUMN     "voidedAt" TIMESTAMP(3),
ADD COLUMN     "voidReason" TEXT;

-- DropIndex: the full unique is replaced by a partial unique (live bills only).
DROP INDEX "Bill_tenancyId_type_period_key";

-- CreateIndex: enforce exactly one LIVE bill per (tenancyId, type, period). Voided
-- rows are exempt (WHERE "voidedAt" IS NULL) so a corrected bill can reuse a voided
-- one's period and the rent cron's create-idempotency keeps working. Prisma's schema
-- cannot express a partial unique index, so it is maintained here in raw SQL.
CREATE UNIQUE INDEX "Bill_tenancyId_type_period_live_key" ON "Bill"("tenancyId", "type", "period") WHERE "voidedAt" IS NULL;
