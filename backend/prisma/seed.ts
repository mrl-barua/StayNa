import { PrismaClient, Role } from '@prisma/client';
import * as bcrypt from 'bcrypt';

const prisma = new PrismaClient();

async function main() {
  // Dev/demo data only — a well-known login and invite code must never reach
  // a real deployment (DEPLOY.md: "do not seed production").
  if (process.env.NODE_ENV === 'production') {
    throw new Error(
      'Refusing to seed: NODE_ENV=production. The seed creates demo credentials for local development only.',
    );
  }

  const ownerEmail = process.env.SEED_OWNER_EMAIL ?? 'owner@example.com';
  const ownerPassword = process.env.SEED_OWNER_PASSWORD ?? 'owner12345';

  const owner = await prisma.user.upsert({
    where: { email: ownerEmail },
    update: {},
    create: {
      role: Role.OWNER,
      email: ownerEmail,
      passwordHash: await bcrypt.hash(ownerPassword, 10),
      name: 'Owner',
    },
  });

  let house = await prisma.boardingHouse.findFirst({
    where: { ownerId: owner.id },
  });
  if (!house) {
    house = await prisma.boardingHouse.create({
      data: {
        ownerId: owner.id,
        name: 'Main Boarding House',
        address: 'Sample Address, Philippines',
      },
    });
  }

  const room = await prisma.room.upsert({
    where: { houseId_name: { houseId: house.id, name: 'Room 1' } },
    update: {},
    create: {
      houseId: house.id,
      name: 'Room 1',
      capacity: 2,
      monthlyRate: 3000,
    },
  });

  // sample invited tenancy with an invite code, for end-to-end testing
  let tenancy = await prisma.tenancy.findFirst({
    where: { roomId: room.id, status: 'INVITED' },
  });
  if (!tenancy) {
    tenancy = await prisma.tenancy.create({
      data: {
        roomId: room.id,
        tenantName: 'Sample Tenant',
        monthlyRent: 3000,
        dueDay: 5,
        moveIn: new Date(),
      },
    });
  }

  const code = 'WELCOME1';
  await prisma.inviteCode.upsert({
    where: { code },
    update: {},
    create: {
      code,
      tenancyId: tenancy.id,
      expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
    },
  });

  console.log(`Owner login:  ${ownerEmail} / ${ownerPassword}`);
  console.log(`Tenant invite code: ${code}`);
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
