-- Admin "Access requests" view: when the super-admin marked this waitlist
-- lead handled (null = still pending). Additive only.
ALTER TABLE "WaitlistLead" ADD COLUMN "handledAt" TIMESTAMP(3);
