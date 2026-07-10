-- House archive (soft delete), mirroring Room.archivedAt: NULL = active.
-- Set by POST /houses/:id/archive once the house has no occupying tenancies
-- or active guests. Archived houses remain in GET /houses (flagged via this
-- column) but reject new rooms/tenancies/invites and are excluded from the
-- tenant vacancy list.
ALTER TABLE "BoardingHouse" ADD COLUMN "archivedAt" TIMESTAMP(3);
