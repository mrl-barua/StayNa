-- Index the remaining unindexed foreign keys (every other FK already has one):
--   InviteCode.tenancyId  — a tenancy's invites list + the ON DELETE CASCADE scan
--   TicketPhoto.ticketId  — a ticket's photos list + the ON DELETE CASCADE scan
CREATE INDEX "InviteCode_tenancyId_idx" ON "InviteCode"("tenancyId");
CREATE INDEX "TicketPhoto_ticketId_idx" ON "TicketPhoto"("ticketId");
