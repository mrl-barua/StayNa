import { PrismaClient } from '@prisma/client';

// Truncate order doesn't matter with CASCADE, but list every table so a fresh
// table added later isn't silently left with rows between tests.
const TABLES = [
  'Notification',
  'PaymentSubmission',
  'Bill',
  'Guest',
  'InviteCode',
  'TicketComment',
  'TicketPhoto',
  'Ticket',
  'Tenancy',
  'RoomItem',
  'Room',
  'BoardingHouse',
  'UpgradeRequest',
  'OwnerBranding',
  'RefreshToken',
  'User',
];

/**
 * Wipe all rows between tests. Guarded so it can only ever run against a database
 * whose name contains "_test" — TRUNCATE CASCADE is irreversible.
 */
export async function resetDb(prisma: PrismaClient): Promise<void> {
  const url = process.env.DATABASE_URL ?? '';
  if (!url.includes('_test')) {
    throw new Error(
      `resetDb refused: DATABASE_URL is not a _test database (got "${url}")`,
    );
  }
  const list = TABLES.map((t) => `"${t}"`).join(', ');
  await prisma.$executeRawUnsafe(
    `TRUNCATE TABLE ${list} RESTART IDENTITY CASCADE;`,
  );
}
