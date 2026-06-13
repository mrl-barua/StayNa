/**
 * One-off bootstrap for the super-admin account.
 *
 *   Dev:    npm run create-admin -- <email> <password> [name]
 *   Docker: docker compose -f docker-compose.prod.yml exec api \
 *             node dist/create-admin.js <email> <password> [name]
 *
 * Idempotent: re-running with the same email updates the password and ensures
 * the user is an active ADMIN.
 */
import { PrismaClient, Role } from '@prisma/client';
import * as bcrypt from 'bcrypt';

async function main() {
  const [emailArg, password, ...nameParts] = process.argv.slice(2);
  const name = nameParts.join(' ') || 'Administrator';
  if (!emailArg || !password) {
    console.error('Usage: create-admin <email> <password> [name]');
    process.exit(1);
  }
  const email = emailArg.toLowerCase();
  const prisma = new PrismaClient();
  try {
    const passwordHash = await bcrypt.hash(password, 10);
    const admin = await prisma.user.upsert({
      where: { email },
      update: { role: Role.ADMIN, passwordHash, name, active: true },
      create: { role: Role.ADMIN, email, passwordHash, name },
    });
    console.log(`✓ Admin ready: ${admin.email} (id ${admin.id})`);
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
