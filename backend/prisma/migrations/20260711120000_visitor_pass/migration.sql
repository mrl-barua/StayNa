-- Visitor passes (IMPROVEMENTS §7): a tenant requests short-stay visit
-- permission (visitor name, visit date, duration) and the owner approves or
-- denies it. Distinct from the paid GUEST tenancy flow — no money moves.
-- Decisions are race-safe conditional PENDING → decided updates at the
-- service layer; the tenant may cancel while still PENDING.

-- CreateEnum
CREATE TYPE "VisitorPassStatus" AS ENUM ('PENDING', 'APPROVED', 'DENIED', 'CANCELLED');

-- CreateTable
CREATE TABLE "VisitorPass" (
    "id" TEXT NOT NULL,
    "tenancyId" TEXT NOT NULL,
    "visitorName" TEXT NOT NULL,
    "visitDate" DATE NOT NULL,
    "durationDays" INTEGER NOT NULL,
    "note" TEXT,
    "status" "VisitorPassStatus" NOT NULL DEFAULT 'PENDING',
    "decisionNote" TEXT,
    "decidedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "VisitorPass_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "VisitorPass_tenancyId_idx" ON "VisitorPass"("tenancyId");

-- CreateIndex
CREATE INDEX "VisitorPass_status_idx" ON "VisitorPass"("status");

-- AddForeignKey
ALTER TABLE "VisitorPass" ADD CONSTRAINT "VisitorPass_tenancyId_fkey" FOREIGN KEY ("tenancyId") REFERENCES "Tenancy"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
