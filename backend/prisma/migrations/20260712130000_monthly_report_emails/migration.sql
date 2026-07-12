-- AlterTable: owner opt-in flag for the monthly emailed report exports
-- (prior-month revenue XLSX + current arrears XLSX, sent on the 1st of each
-- month by MonthlyReportEmailCron). Defaults off; available regardless of
-- tier — the cron applies the same PRO gate as the report endpoints.
ALTER TABLE "User" ADD COLUMN "monthlyReportEmails" BOOLEAN NOT NULL DEFAULT false;
