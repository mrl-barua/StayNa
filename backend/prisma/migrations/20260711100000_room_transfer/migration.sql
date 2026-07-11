-- Tenant room transfer (IMPROVEMENTS §7): append-only history of moves between
-- rooms — which rooms, the effective date and the rent before/after. The
-- billing treatment (voided + prorated replacement bills) lives on the Bill
-- rows and the TRANSFER_TENANCY audit entry. fromRoomId/toRoomId are plain ids
-- (the AuditLog/ReminderLog pattern — no Room FK); tenancyId keeps a real FK
-- like Bill.

-- CreateTable
CREATE TABLE "RoomTransfer" (
    "id" TEXT NOT NULL,
    "tenancyId" TEXT NOT NULL,
    "fromRoomId" TEXT NOT NULL,
    "toRoomId" TEXT NOT NULL,
    "effectiveDate" DATE NOT NULL,
    "oldRent" DECIMAL(10,2) NOT NULL,
    "newRent" DECIMAL(10,2) NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "RoomTransfer_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "RoomTransfer_tenancyId_idx" ON "RoomTransfer"("tenancyId");

-- AddForeignKey
ALTER TABLE "RoomTransfer" ADD CONSTRAINT "RoomTransfer_tenancyId_fkey" FOREIGN KEY ("tenancyId") REFERENCES "Tenancy"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
