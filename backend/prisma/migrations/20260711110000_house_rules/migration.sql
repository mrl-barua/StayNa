-- House rules & policies. An owner defines ordered rules per house (curfew,
-- visitors, noise, ...); tenants read them and may acknowledge them once per
-- tenancy. Acknowledgement is deliberately version-free: rule edits never
-- reset it, the row just records that the tenant confirmed reading the rules
-- as they stood at acknowledgedAt.

-- CreateTable
CREATE TABLE "HouseRule" (
    "id" TEXT NOT NULL,
    "houseId" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "body" TEXT NOT NULL,
    "sortOrder" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "HouseRule_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "HouseRule_houseId_idx" ON "HouseRule"("houseId");

-- AddForeignKey
ALTER TABLE "HouseRule" ADD CONSTRAINT "HouseRule_houseId_fkey" FOREIGN KEY ("houseId") REFERENCES "BoardingHouse"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- CreateTable
CREATE TABLE "HouseRuleAcknowledgement" (
    "id" TEXT NOT NULL,
    "tenancyId" TEXT NOT NULL,
    "acknowledgedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "HouseRuleAcknowledgement_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "HouseRuleAcknowledgement_tenancyId_key" ON "HouseRuleAcknowledgement"("tenancyId");

-- AddForeignKey
ALTER TABLE "HouseRuleAcknowledgement" ADD CONSTRAINT "HouseRuleAcknowledgement_tenancyId_fkey" FOREIGN KEY ("tenancyId") REFERENCES "Tenancy"("id") ON DELETE CASCADE ON UPDATE CASCADE;
