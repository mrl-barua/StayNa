-- Payment terms per tenancy (IMPROVEMENTS.md §7): the agreed grace period,
-- accepted payment methods and late-payment rules between tenant and owner.
-- graceDays only shifts the OVERDUE classification derived in bill-status.ts
-- (and every SQL/aggregate that mirrors it) — the stored bill dueDate never
-- changes. Defaulting graceDays to 0 keeps every existing tenancy's overdue
-- behavior identical to before this migration.

-- AlterTable
ALTER TABLE "Tenancy" ADD COLUMN "graceDays" INTEGER NOT NULL DEFAULT 0,
ADD COLUMN "acceptedMethods" VARCHAR(300),
ADD COLUMN "lateRules" VARCHAR(500);
