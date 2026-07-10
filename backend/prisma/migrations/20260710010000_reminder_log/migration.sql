-- Dedup ledger for the due-date reminder cron. One row per (bill, reminder type);
-- the compound unique index replaces the old per-bill findFirst on an unindexed
-- Notification JSON path and is the single-send arbiter under concurrency.
CREATE TABLE "ReminderLog" (
    "id" TEXT NOT NULL,
    "billId" TEXT NOT NULL,
    "type" TEXT NOT NULL,
    "sentAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "ReminderLog_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "ReminderLog_billId_type_key" ON "ReminderLog"("billId", "type");

-- Backfill from the notifications that used to BE the dedup state, so the first
-- post-deploy run doesn't re-send every historical reminder. gen_random_uuid()
-- is built into Postgres 13+. ON CONFLICT tolerates any stray duplicates.
INSERT INTO "ReminderLog" ("id", "billId", "type", "sentAt")
SELECT gen_random_uuid(), n."payload"->>'billId', n."type", n."createdAt"
FROM "Notification" n
WHERE n."type" IN ('BILL_DUE_SOON', 'BILL_DUE_TODAY', 'BILL_OVERDUE')
  AND n."payload" ? 'billId'
ON CONFLICT ("billId", "type") DO NOTHING;
