-- AlterTable: temp-password rotation flag. Set when an admin issues a
-- temporary password (create-owner / reset-password), cleared when the user
-- changes their own password. Clients read it from the login/me payloads to
-- force a change-password prompt.
ALTER TABLE "User" ADD COLUMN "mustChangePassword" BOOLEAN NOT NULL DEFAULT false;
