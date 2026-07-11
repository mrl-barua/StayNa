-- Subscription lifecycle (downgrade requests, cancel-at-period-end,
-- auto-downgrade + over-cap auto-lock): adds the cancellation flag the daily
-- maintenance cron reads to auto-downgrade a lapsed, cancelled subscription
-- to FREE. Downgrade requests reuse the existing UpgradeRequest table (no
-- schema change needed there) and the new notification types are plain
-- strings (NotificationType is a const map, not a Prisma enum).

-- AlterTable
ALTER TABLE "User" ADD COLUMN "subscriptionCancelledAt" TIMESTAMP(3);
