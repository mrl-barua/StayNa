import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { ThrottlerGuard } from '@nestjs/throttler';
import { Prisma, Role, TenancyStatus, Tier } from '@prisma/client';
import * as bcrypt from 'bcrypt';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { DueDateRemindersCron } from '../src/bills/due-date-reminders.cron';
import { RentBillsCron } from '../src/bills/rent-bills.cron';
import { TemplateBillsCron } from '../src/bills/template-bills.cron';
import { AppThrottlerGuard } from '../src/common/guards/app-throttler.guard';
import { PrismaService } from '../src/prisma/prisma.service';
import { resetDb } from './helpers/db';
import { applyGlobalPrefix } from './helpers/prefix';

const PASSWORD = 'Password123!';
// Bill status derives against the MANILA calendar date (manilaToday), so the
// test must build dueDate the same way — toISOString() alone is the UTC date,
// which is yesterday in Manila between 00:00 and 08:00 PHT and made a
// due-today bill assert OVERDUE instead of UNPAID in late-UTC CI runs.
const ymd = (d: Date) =>
  new Date(d.getTime() + 8 * 60 * 60 * 1000).toISOString().slice(0, 10);
// Uploads are validated by magic bytes, not the declared mime — proofs must
// open with a real JPEG signature (FF D8 FF) to be accepted.
const JPEG_PROOF = Buffer.concat([
  Buffer.from([0xff, 0xd8, 0xff, 0xe0]),
  Buffer.from('e2e-proof-bytes'),
]);

describe('Money path (e2e)', () => {
  let app: INestApplication;
  let prisma: PrismaService;
  let ownerToken: string;
  let tenantToken: string;
  let tenancyId: string;

  beforeAll(async () => {
    const moduleRef: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    })
      // Money flow under test — keep rate-limiting and the boot-time crons out of it.
      // (The app registers AppThrottlerGuard, a ThrottlerGuard subclass; override
      // both tokens so the guard stays disabled regardless of registration form.)
      .overrideGuard(ThrottlerGuard)
      .useValue({ canActivate: () => true })
      .overrideGuard(AppThrottlerGuard)
      .useValue({ canActivate: () => true })
      .overrideProvider(RentBillsCron)
      .useValue({})
      .overrideProvider(DueDateRemindersCron)
      .useValue({})
      .overrideProvider(TemplateBillsCron)
      .useValue({})
      .compile();

    app = moduleRef.createNestApplication();
    applyGlobalPrefix(app);
    app.useGlobalPipes(
      new ValidationPipe({ whitelist: true, transform: true }),
    );
    await app.init();
    prisma = app.get(PrismaService);
  });

  afterAll(async () => {
    await app.close();
  });

  beforeEach(async () => {
    await resetDb(prisma);
    const passwordHash = await bcrypt.hash(PASSWORD, 10);
    const today = new Date();
    const moveIn = new Date(today.getTime() - 30 * 24 * 60 * 60 * 1000);

    const owner = await prisma.user.create({
      data: {
        role: Role.OWNER,
        email: 'owner@e2e.test',
        passwordHash,
        name: 'Owner',
        tier: Tier.PRO, // SOA is Pro-gated
      },
    });
    const tenant = await prisma.user.create({
      data: {
        role: Role.TENANT,
        email: 'tenant@e2e.test',
        passwordHash,
        name: 'Tenant',
      },
    });
    const house = await prisma.boardingHouse.create({
      data: { ownerId: owner.id, name: 'Sunrise', address: '123 Mabini St' },
    });
    const room = await prisma.room.create({
      data: {
        houseId: house.id,
        name: 'A1',
        monthlyRate: new Prisma.Decimal(4500),
      },
    });
    const tenancy = await prisma.tenancy.create({
      data: {
        roomId: room.id,
        userId: tenant.id,
        tenantName: 'Tenant',
        monthlyRent: new Prisma.Decimal(4500),
        dueDay: 5,
        moveIn,
        status: TenancyStatus.ACTIVE,
      },
    });
    tenancyId = tenancy.id;
    ownerToken = await login('owner@e2e.test');
    tenantToken = await login('tenant@e2e.test');
  });

  const server = () => app.getHttpServer();
  const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

  async function login(email: string): Promise<string> {
    const res = await request(server())
      .post('/v1/auth/login')
      .send({ email, password: PASSWORD })
      .expect(200);
    return res.body.accessToken as string;
  }

  function closing(): Promise<request.Response> {
    return request(server())
      .get(`/v1/tenancies/${tenancyId}/soa`)
      .set(auth(ownerToken))
      .expect(200);
  }

  it('bill → pending submit → accept → SOA reconciles → void nets to zero', async () => {
    const dueDate = ymd(new Date());

    // 1. Owner creates a ₱1000 charge.
    const created = await request(server())
      .post(`/v1/tenancies/${tenancyId}/bills`)
      .set(auth(ownerToken))
      .send({ description: 'Electricity', amount: 1000, dueDate })
      .expect(201);
    const billId = created.body.id as string;
    expect(created.body.status).toBe('UNPAID');

    // SOA: one charge, no payments → closing 1000.
    expect((await closing()).body.closingBalance).toBe('1000.00');

    // 2. Tenant submits a partial PENDING payment of ₱400 with a proof image.
    await request(server())
      .post(`/v1/bills/${billId}/payments`)
      .set(auth(tenantToken))
      .field('amount', '400')
      .attach('proof', JPEG_PROOF, {
        filename: 'proof.jpg',
        contentType: 'image/jpeg',
      })
      .expect(201);

    // SOA: pending memo shows 400, but the running balance only counts ACCEPTED.
    let soa = await closing();
    expect(soa.body.closingBalance).toBe('1000.00');
    expect(soa.body.memos.pending.total).toBe('400.00');

    // 3. Owner accepts the payment.
    const queue = await request(server())
      .get('/v1/payments')
      .set(auth(ownerToken))
      .expect(200);
    const paymentId = queue.body.items[0].id as string;
    await request(server())
      .post(`/v1/payments/${paymentId}/accept`)
      .set(auth(ownerToken))
      .expect(201);

    // SOA reconciles: 1000 charge − 400 accepted = 600.
    soa = await closing();
    expect(soa.body.closingBalance).toBe('600.00');
    expect(soa.body.memos.pending.total).toBe('0.00');

    // 4. Owner voids the bill — it AND its accepted payment leave the ledger.
    await request(server())
      .post(`/v1/bills/${billId}/void`)
      .set(auth(ownerToken))
      .send({ reason: 'Wrong amount — re-issued' })
      .expect(201);

    // The voided bill 404s, and the statement returns to the pre-bill value.
    await request(server())
      .get(`/v1/bills/${billId}`)
      .set(auth(ownerToken))
      .expect(404);
    soa = await closing();
    expect(soa.body.closingBalance).toBe('0.00');
    expect(soa.body.memos.pending.total).toBe('0.00');

    // The pending submission was auto-rejected, so the owner's queue is empty.
    const afterVoid = await request(server())
      .get('/v1/payments?status=PENDING')
      .set(auth(ownerToken))
      .expect(200);
    expect(afterVoid.body.items).toHaveLength(0);
    expect(afterVoid.body.nextCursor).toBeNull();
  });

  it('a rejected payment never affects the ledger', async () => {
    const dueDate = ymd(new Date());
    const created = await request(server())
      .post(`/v1/tenancies/${tenancyId}/bills`)
      .set(auth(ownerToken))
      .send({ description: 'Water', amount: 500, dueDate })
      .expect(201);
    const billId = created.body.id as string;

    await request(server())
      .post(`/v1/bills/${billId}/payments`)
      .set(auth(tenantToken))
      .field('amount', '500')
      .attach('proof', JPEG_PROOF, {
        filename: 'p.jpg',
        contentType: 'image/jpeg',
      })
      .expect(201);
    const queue = await request(server())
      .get('/v1/payments')
      .set(auth(ownerToken))
      .expect(200);
    await request(server())
      .post(`/v1/payments/${queue.body.items[0].id}/reject`)
      .set(auth(ownerToken))
      .send({ reason: 'Reference does not match' })
      .expect(201);

    const soa = await closing();
    expect(soa.body.closingBalance).toBe('500.00'); // full charge still owed
    expect(soa.body.memos.pending.total).toBe('0.00'); // rejected ≠ pending
  });
});
