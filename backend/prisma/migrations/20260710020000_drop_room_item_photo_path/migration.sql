-- RoomItem.photoPath was dead schema: room-inventory photos were never
-- implemented end-to-end (no DTO field, no upload route, no client read), so
-- the column only ever held NULLs. Dropping it keeps the schema honest;
-- re-introducing photos later is a plain additive migration.
ALTER TABLE "RoomItem" DROP COLUMN "photoPath";
