-- Ordering fast-follows (IMPROVEMENTS §6): stock/inventory counts on catalog
-- items (reserve-on-place, race-safe conditional decrement; restock on tenant
-- cancel, owner reject/cancel, and refund — null stays untracked/unlimited),
-- an optional tenant-requested delivery time-slot on orders, and an owner
-- refund action for CONFIRMED orders (new terminal OrderStatus).

-- AlterEnum
ALTER TYPE "OrderStatus" ADD VALUE 'REFUNDED';

-- CreateEnum
CREATE TYPE "OrderSlot" AS ENUM ('MORNING', 'AFTERNOON', 'EVENING');

-- AlterTable
ALTER TABLE "CatalogItem" ADD COLUMN "stockCount" INTEGER;

-- AlterTable
ALTER TABLE "Order" ADD COLUMN "requestedSlot" "OrderSlot";
