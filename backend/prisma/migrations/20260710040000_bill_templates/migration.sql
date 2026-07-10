-- Recurring non-rent billing (utility templates). An owner configures a
-- BillTemplate once (e.g. "Electricity", ₱450, due day 5) and the
-- template-bills cron issues one EXTRA bill per tenancy per period.
-- tenancyId NULL = house-wide (fans out to every ACTIVE tenancy in the house).

-- CreateTable
CREATE TABLE "BillTemplate" (
    "id" TEXT NOT NULL,
    "houseId" TEXT NOT NULL,
    "tenancyId" TEXT,
    "description" TEXT NOT NULL,
    "amount" DECIMAL(10,2) NOT NULL,
    "dueDay" INTEGER NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "BillTemplate_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "BillTemplate_houseId_idx" ON "BillTemplate"("houseId");

-- CreateIndex
CREATE INDEX "BillTemplate_tenancyId_idx" ON "BillTemplate"("tenancyId");

-- AddForeignKey
ALTER TABLE "BillTemplate" ADD CONSTRAINT "BillTemplate_houseId_fkey" FOREIGN KEY ("houseId") REFERENCES "BoardingHouse"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BillTemplate" ADD CONSTRAINT "BillTemplate_tenancyId_fkey" FOREIGN KEY ("tenancyId") REFERENCES "Tenancy"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- Provenance + dedup key for template-generated bills.
ALTER TABLE "Bill" ADD COLUMN "templateId" TEXT;

-- AddForeignKey
ALTER TABLE "Bill" ADD CONSTRAINT "Bill_templateId_fkey" FOREIGN KEY ("templateId") REFERENCES "BillTemplate"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- CreateIndex
CREATE INDEX "Bill_templateId_idx" ON "Bill"("templateId");

-- Template-generated bills are EXTRA bills WITH a period set, so the existing
-- one-LIVE-bill-per-(tenancy, type, period) partial unique would wrongly collide
-- two different templates billing the same tenancy for the same period. Narrow
-- it to non-template bills — its semantics for RENT/GUEST (and manual EXTRA,
-- whose period stays NULL) are unchanged.
DROP INDEX "Bill_tenancyId_type_period_live_key";
CREATE UNIQUE INDEX "Bill_tenancyId_type_period_live_key" ON "Bill"("tenancyId", "type", "period") WHERE "voidedAt" IS NULL AND "templateId" IS NULL;

-- One LIVE bill per (tenancy, template, period): the template cron's dedup
-- backstop against concurrent runs, mirroring the rent cron. Voided rows are
-- excluded so an owner can hand-issue a corrected bill on a voided period; the
-- cron's pre-check deliberately ignores voidedAt (void = waive this period).
CREATE UNIQUE INDEX "Bill_tenancyId_templateId_period_live_key" ON "Bill"("tenancyId", "templateId", "period") WHERE "voidedAt" IS NULL AND "templateId" IS NOT NULL;
