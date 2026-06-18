-- Index the foreign keys hit on hot read paths that previously table-scanned:
--   BoardingHouse.ownerId — "list my houses" (owner dashboard, every house query)
--   RoomItem.roomId       — a room's inventory list
CREATE INDEX "BoardingHouse_ownerId_idx" ON "BoardingHouse"("ownerId");
CREATE INDEX "RoomItem_roomId_idx" ON "RoomItem"("roomId");
