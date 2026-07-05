-- AlterTable: rotation timestamp for the refresh-token reuse grace window.
-- A used refresh token is no longer deleted on rotation; it is stamped
-- `rotatedAt` and stays accepted for a short grace period so concurrent
-- refreshes don't race each other into a 401. Reuse past the window deletes
-- the row and rejects.
ALTER TABLE "RefreshToken" ADD COLUMN "rotatedAt" TIMESTAMP(3);
