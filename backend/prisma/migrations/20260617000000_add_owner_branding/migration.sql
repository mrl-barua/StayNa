-- CreateEnum
CREATE TYPE "BrandPreset" AS ENUM ('DEFAULT', 'JAPANESE', 'FOREST', 'SUNSET');

-- CreateTable
CREATE TABLE "OwnerBranding" (
    "ownerId" TEXT NOT NULL,
    "preset" "BrandPreset" NOT NULL DEFAULT 'DEFAULT',
    "accentHex" TEXT,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "OwnerBranding_pkey" PRIMARY KEY ("ownerId")
);

-- AddForeignKey
ALTER TABLE "OwnerBranding" ADD CONSTRAINT "OwnerBranding_ownerId_fkey" FOREIGN KEY ("ownerId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
