-- Email verification (soft) + self-service account deletion.
--
-- "emailVerifiedAt": stamped when the user proves inbox control via the
-- emailed 6-digit code. NULL = unverified; login is never blocked on it.
-- "deletedAt": self-service soft delete — the row stays (active=false), PII is
-- anonymized, the email replaced by a tombstone so the original address can be
-- re-registered; financial ledger rows are preserved per the retention policy.
ALTER TABLE "User" ADD COLUMN "emailVerifiedAt" TIMESTAMP(3);
ALTER TABLE "User" ADD COLUMN "deletedAt" TIMESTAMP(3);

-- CreateTable: email-verification codes, mirroring PasswordResetCode. Only the
-- SHA-256 hex hash of the emailed 6-digit code is stored; codes are single-use
-- ("usedAt"), expire 15 minutes after issue and are invalidated after 5 failed
-- verification attempts.
CREATE TABLE "EmailVerificationCode" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "codeHash" TEXT NOT NULL,
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "usedAt" TIMESTAMP(3),
    "attempts" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "EmailVerificationCode_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "EmailVerificationCode_userId_idx" ON "EmailVerificationCode"("userId");

-- AddForeignKey
ALTER TABLE "EmailVerificationCode" ADD CONSTRAINT "EmailVerificationCode_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
