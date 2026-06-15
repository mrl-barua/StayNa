import {
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { PaymentStatus, Prisma, Role, Tier } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { StatementsService } from './statements.service';

const D = (v: number) => new Prisma.Decimal(v);
const date = (s: string) => new Date(`${s}T00:00:00.000Z`);
const OWNER = { id: 'owner-1', role: Role.OWNER };

function tenancyRow(tier: Tier = Tier.PRO) {
  return {
    tenantName: 'Maria Santos',
    moveIn: date('2026-01-01'),
    depositHeld: D(5000),
    advanceHeld: D(0),
    room: {
      name: 'Room 1',
      house: {
        name: 'Sunrise',
        address: '123 Mabini St',
        owner: { name: 'Owner', tier },
      },
    },
  };
}

// Bills: rent + guest both due 2026-01-05, rent due 2026-02-05.
const BILLS = [
  { description: 'Monthly rent — Jan 2026', amount: D(8000), dueDate: date('2026-01-05') },
  { description: 'Guest fee — Jan 2026 (Alice)', amount: D(250), dueDate: date('2026-01-05') },
  { description: 'Monthly rent — Feb 2026', amount: D(8000), dueDate: date('2026-02-05') },
];
// Accepted payments 2026-01-10 (8000) and 2026-01-12 (250); one pending Feb.
const PAYMENTS = [
  {
    amount: D(8000),
    status: PaymentStatus.ACCEPTED,
    decidedAt: date('2026-01-10'),
    createdAt: date('2026-01-09'),
  },
  {
    amount: D(250),
    status: PaymentStatus.ACCEPTED,
    decidedAt: date('2026-01-12'),
    createdAt: date('2026-01-11'),
  },
  {
    amount: D(8000),
    status: PaymentStatus.PENDING,
    decidedAt: null,
    createdAt: date('2026-02-06'),
  },
];

async function buildService(prismaMock: object): Promise<StatementsService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      StatementsService,
      { provide: PrismaService, useValue: prismaMock },
    ],
  }).compile();
  return module.get<StatementsService>(StatementsService);
}

function prismaWith(tenancy: unknown) {
  return {
    tenancy: { findFirst: jest.fn().mockResolvedValue(tenancy) },
    bill: { findMany: jest.fn().mockResolvedValue(BILLS) },
    paymentSubmission: { findMany: jest.fn().mockResolvedValue(PAYMENTS) },
  };
}

describe('StatementsService.buildStatement — ledger math', () => {
  it('computes opening 0, running balance, totals, closing, and pending memo', async () => {
    const svc = await buildService(prismaWith(tenancyRow()));

    const s = await svc.buildStatement(OWNER, 't1', '2026-01-01', '2026-12-31');

    expect(s.openingBalance).toBe('0.00');
    expect(s.entries).toHaveLength(5);
    // 8000 + 250 charges, then -8000, -250 payments, then +8000 charge
    expect(s.entries.map((e) => e.balance)).toEqual([
      '8000.00',
      '8250.00',
      '250.00',
      '0.00',
      '8000.00',
    ]);
    expect(s.totals).toEqual({ charges: '16250.00', payments: '8250.00' });
    expect(s.closingBalance).toBe('8000.00');
    expect(s.memos.depositHeld).toBe('5000.00');
    expect(s.memos.pending).toEqual({ count: 1, total: '8000.00' });
  });

  it('carries an opening balance from history before `from`', async () => {
    const svc = await buildService(prismaWith(tenancyRow()));

    // from 2026-01-11: charges 8000+250 due 1/5 minus the 8000 paid 1/10 = 250
    const s = await svc.buildStatement(OWNER, 't1', '2026-01-11', '2026-12-31');

    expect(s.openingBalance).toBe('250.00');
    // In range: payment 250 (1/12) then rent 8000 (2/5)
    expect(s.entries).toHaveLength(2);
    expect(s.entries.map((e) => e.balance)).toEqual(['0.00', '8000.00']);
    expect(s.closingBalance).toBe('8000.00');
  });

  it('uses move-in → today when no range is given (opening 0)', async () => {
    const svc = await buildService(prismaWith(tenancyRow()));
    const s = await svc.buildStatement(OWNER, 't1');
    expect(s.period.from).toBe('2026-01-01'); // tenancy.moveIn
    expect(s.openingBalance).toBe('0.00');
  });
});

describe('StatementsService.buildStatement — access & gating', () => {
  it('throws NotFound when the tenancy is not visible to the requester', async () => {
    const svc = await buildService(prismaWith(null));
    await expect(svc.buildStatement(OWNER, 't1')).rejects.toThrow(
      NotFoundException,
    );
  });

  it('throws Forbidden when the owner is not on PRO', async () => {
    const svc = await buildService(prismaWith(tenancyRow(Tier.FREE)));
    await expect(svc.buildStatement(OWNER, 't1')).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('lets an admin bypass the PRO gate', async () => {
    const svc = await buildService(prismaWith(tenancyRow(Tier.FREE)));
    const s = await svc.buildStatement(
      { id: 'admin-1', role: Role.ADMIN },
      't1',
      '2026-01-01',
      '2026-12-31',
    );
    expect(s.closingBalance).toBe('8000.00');
  });

  it('rejects from > to', async () => {
    const svc = await buildService(prismaWith(tenancyRow()));
    await expect(
      svc.buildStatement(OWNER, 't1', '2026-12-31', '2026-01-01'),
    ).rejects.toThrow(BadRequestException);
  });

  it('rejects a malformed date', async () => {
    const svc = await buildService(prismaWith(tenancyRow()));
    await expect(
      svc.buildStatement(OWNER, 't1', '06/15/2026'),
    ).rejects.toThrow(BadRequestException);
  });
});
