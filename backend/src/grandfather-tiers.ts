/**
 * Launch migration: place each existing owner on the smallest tier that covers
 * their current usage, at no charge — so nobody is locked out on day one. Never
 * downgrades (an admin's manual upgrade survives), which also makes it
 * idempotent: re-running changes nothing once everyone fits.
 *
 *   Dry run: npm run grandfather-tiers -- --dry-run
 *   Apply:   npm run grandfather-tiers
 *   Docker:  node dist/grandfather-tiers.js [--dry-run]
 */
import { PrismaClient, Role } from '@prisma/client';
import { higherTier, requiredTierFor } from './subscription/tier-sizing';

async function main() {
  const dryRun = process.argv.slice(2).includes('--dry-run');
  const prisma = new PrismaClient();
  try {
    const owners = await prisma.user.findMany({
      where: { role: Role.OWNER },
      select: {
        id: true,
        name: true,
        tier: true,
        houses: {
          select: {
            rooms: { where: { archivedAt: null }, select: { id: true } },
          },
        },
      },
    });

    let changed = 0;
    for (const owner of owners) {
      const houseCount = owner.houses.length;
      const maxRooms = owner.houses.reduce(
        (max, h) => Math.max(max, h.rooms.length),
        0,
      );
      const required = requiredTierFor(houseCount, maxRooms);
      const target = higherTier(owner.tier, required); // never downgrade
      if (target === owner.tier) continue;

      changed++;
      console.log(
        `${owner.name} (${owner.id}): ${owner.tier} -> ${target} ` +
          `[${houseCount} house(s), max ${maxRooms} room(s)]`,
      );
      if (!dryRun) {
        await prisma.user.update({
          where: { id: owner.id },
          data: { tier: target },
        });
      }
    }

    console.log(
      `${dryRun ? '[dry-run] ' : ''}${changed} of ${owners.length} ` +
        `owner(s) ${dryRun ? 'would be resized' : 'resized'}.`,
    );
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
