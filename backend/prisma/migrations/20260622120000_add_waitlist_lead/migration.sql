-- Phase 2.5 — marketing-site waitlist leads. One row per email (deduped via the
-- unique index below); a re-submission upserts the existing row. Additive only.
CREATE TABLE "WaitlistLead" (
    "id" TEXT NOT NULL,
    "email" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "houses" TEXT NOT NULL,
    "message" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "WaitlistLead_pkey" PRIMARY KEY ("id")
);

-- One lead per email: enables the upsert-by-email dedup.
CREATE UNIQUE INDEX "WaitlistLead_email_key" ON "WaitlistLead"("email");
