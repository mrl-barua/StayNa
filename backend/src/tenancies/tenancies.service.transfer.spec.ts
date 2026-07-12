/**
 * Unit tests for TenanciesService.transfer() (room transfer + ledger rewrite).
 *
 * Fixed Manila "today" = 2026-07-15, so:
 *  - the current billing period is July 2026 (period key "2026-07",
 *    currentPeriodStart = 2026-07-01).
 *  - the furthest schedulable period is August 2026 (nextPeriodEnd = 2026-08-31).
 *  - todayPeriod (for the future-reissue/pre-issue branches) is "2026-07".
 */

jest.mock('../bills/manila-date', () => ({
  manilaToday: () => new Date(Date.UTC(2026, 6, 15)), // 2026-07-15
}));

import { ConflictException, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test, TestingModule } from '@nestjs/testing';
import { PaymentStatus, Prisma, TenancyStatus } from '@prisma/client';
import { BillsService } from '../bills/bills.service';
import { BrandingService } from '../branding/branding.service';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { RoomsService } from '../rooms/rooms.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { TenanciesService } from './tenancies.service';

const OWNER_ID = 'owner-uuid';
const TENANCY_ID = 'tenancy-uuid';
const FROM_ROOM_ID = 'from-room-uuid';
const TARGET_ROOM_ID = 'target-room-uuid';
const TENANT_USER_ID = 'tenant-user-uuid';

const D = (n: number) => new Prisma.Decimal(n);

function makeTenancy(over: Partial<Record<string, unknown>> = {}) {
  return {
    id: TENANCY_ID,
    roomId: FROM_ROOM_ID,
    dueDay: 5,
    moveIn: new Date('2026-01-01'),
    userId: TENANT_USER_ID,
    status: TenancyStatus.ACTIVE,
    monthlyRent: D(5000),
    room: { id: FROM_ROOM_ID, name: 'Room A' },
    ...over,
  };
}

function makeTargetRoom(over: Partial<Record<string, unknown>> = {}) {
  return {
    id: TARGET_ROOM_ID,
    name: 'Room B',
    capacity: 2,
    archivedAt: null,
    house: { archivedAt: null },
    ...over,
  };
}

/** Builds the tx the SERIALIZABLE transaction hands to applyTransferLedger. */
function makeTx() {
  let billCounter = 0;
  return {
    tenancy: {
      count: jest.fn().mockResolvedValue(0),
      update: jest.fn().mockImplementation(({ data }) =>
        Promise.resolve({ id: TENANCY_ID, ...data }),
      ),
    },
    guest: { count: jest.fn().mockResolvedValue(0) },
    bill: {
      findFirst: jest.fn().mockResolvedValue(null),
      findMany: jest.fn().mockResolvedValue([]),
      create: jest.fn().mockImplementation(({ data }) =>
        Promise.resolve({ id: `bill-${billCounter++}`, ...data }),
      ),
    },
    roomTransfer: { create: jest.fn().mockResolvedValue({ id: 'transfer-1' }) },
    auditLog: { create: jest.fn().mockResolvedValue({}) },
  };
}

function buildMocks(opts: {
  tenancy?: ReturnType<typeof makeTenancy> | null;
  targetRoom?: ReturnType<typeof makeTargetRoom> | null;
} = {}) {
  const tx = makeTx();
  const tenancy = opts.tenancy === undefined ? makeTenancy() : opts.tenancy;
  const targetRoom =
    opts.targetRoom === undefined ? makeTargetRoom() : opts.targetRoom;
  const prisma = {
    tenancy: { findFirst: jest.fn().mockResolvedValue(tenancy) },
    room: { findFirst: jest.fn().mockResolvedValue(targetRoom) },
    $transaction: jest.fn(
      (cb: (t: typeof tx) => unknown, _opts?: unknown) => cb(tx),
    ),
  };
  const subscription = {
    assertRoomUnlocked: jest.fn().mockResolvedValue(undefined),
  };
  const bills = { voidBill: jest.fn().mockResolvedValue({}) };
  const notifications = { create: jest.fn().mockResolvedValue({}) };
  return { prisma, tx, subscription, bills, notifications };
}

async function buildService(m: ReturnType<typeof buildMocks>) {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      TenanciesService,
      { provide: PrismaService, useValue: m.prisma },
      { provide: RoomsService, useValue: {} },
      { provide: SubscriptionService, useValue: m.subscription },
      {
        provide: BrandingService,
        useValue: { resolveForOwner: jest.fn().mockResolvedValue({}) },
      },
      { provide: BillsService, useValue: m.bills },
      { provide: NotificationsService, useValue: m.notifications },
      { provide: ConfigService, useValue: { get: () => undefined } },
    ],
  }).compile();
  return module.get<TenanciesService>(TenanciesService);
}

const DTO = { roomId: TARGET_ROOM_ID, effectiveDate: '2026-07-20' };

describe('TenanciesService.transfer() guards', () => {
  it('tenancy not found -> NotFoundException, no transaction attempted', async () => {
    const m = buildMocks({ tenancy: null });
    const svc = await buildService(m);

    await expect(svc.transfer(OWNER_ID, TENANCY_ID, DTO)).rejects.toThrow(
      NotFoundException,
    );
    expect(m.prisma.$transaction).not.toHaveBeenCalled();
  });

  it('non-ACTIVE tenancy -> ConflictException', async () => {
    const m = buildMocks({
      tenancy: makeTenancy({ status: TenancyStatus.ARCHIVED }),
    });
    const svc = await buildService(m);

    await expect(svc.transfer(OWNER_ID, TENANCY_ID, DTO)).rejects.toThrow(
      ConflictException,
    );
  });

  it('target room is the current room -> ConflictException', async () => {
    const m = buildMocks();
    const svc = await buildService(m);

    await expect(
      svc.transfer(OWNER_ID, TENANCY_ID, { ...DTO, roomId: FROM_ROOM_ID }),
    ).rejects.toThrow(ConflictException);
  });

  it("target room not found (cross-owner IDOR) -> NotFoundException", async () => {
    const m = buildMocks({ targetRoom: null });
    const svc = await buildService(m);

    await expect(svc.transfer(OWNER_ID, TENANCY_ID, DTO)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('archived target room -> ConflictException', async () => {
    const m = buildMocks({
      targetRoom: makeTargetRoom({ archivedAt: new Date() }),
    });
    const svc = await buildService(m);

    await expect(svc.transfer(OWNER_ID, TENANCY_ID, DTO)).rejects.toThrow(
      ConflictException,
    );
  });

  it("target room's house archived -> ConflictException", async () => {
    const m = buildMocks({
      targetRoom: makeTargetRoom({ house: { archivedAt: new Date() } }),
    });
    const svc = await buildService(m);

    await expect(svc.transfer(OWNER_ID, TENANCY_ID, DTO)).rejects.toThrow(
      ConflictException,
    );
  });

  it('effective date before the current billing period -> ConflictException', async () => {
    const m = buildMocks();
    const svc = await buildService(m);

    await expect(
      svc.transfer(OWNER_ID, TENANCY_ID, { ...DTO, effectiveDate: '2026-06-15' }),
    ).rejects.toThrow(ConflictException);
  });

  it('effective date more than one billing period ahead -> ConflictException', async () => {
    const m = buildMocks();
    const svc = await buildService(m);

    await expect(
      svc.transfer(OWNER_ID, TENANCY_ID, { ...DTO, effectiveDate: '2026-09-15' }),
    ).rejects.toThrow(ConflictException);
  });

  it('effective date before the move-in date -> ConflictException', async () => {
    const m = buildMocks({
      tenancy: makeTenancy({ moveIn: new Date('2026-07-25') }),
    });
    const svc = await buildService(m);

    await expect(
      svc.transfer(OWNER_ID, TENANCY_ID, { ...DTO, effectiveDate: '2026-07-20' }),
    ).rejects.toThrow(ConflictException);
  });

  it('calls assertRoomUnlocked for the TARGET room before the transaction', async () => {
    const m = buildMocks();
    const svc = await buildService(m);

    await svc.transfer(OWNER_ID, TENANCY_ID, DTO);

    expect(m.subscription.assertRoomUnlocked).toHaveBeenCalledWith(
      TARGET_ROOM_ID,
    );
  });

  it('target room at capacity -> ConflictException, ledger untouched', async () => {
    const m = buildMocks();
    m.tx.tenancy.count.mockResolvedValue(2); // == capacity (2)
    const svc = await buildService(m);

    await expect(svc.transfer(OWNER_ID, TENANCY_ID, DTO)).rejects.toThrow(
      ConflictException,
    );
    expect(m.tx.bill.create).not.toHaveBeenCalled();
  });
});

describe('TenanciesService.transfer() — no bill yet for the period (rent unchanged)', () => {
  it('issues a prorated close-out + new-room bill pair, updates the tenancy, notifies the tenant', async () => {
    const m = buildMocks();
    const svc = await buildService(m);

    const result = await svc.transfer(OWNER_ID, TENANCY_ID, DTO); // effective 2026-07-20

    expect(m.tx.bill.create).toHaveBeenCalledTimes(2);
    const [closeOut, newRoom] = m.tx.bill.create.mock.calls.map((c) => c[0].data);
    expect(closeOut.description).toContain('Room A');
    expect(closeOut.description).toContain('close-out');
    expect(newRoom.description).toContain('Room B');
    expect(newRoom.description).toContain('prorated');
    // Exactly one of the pair carries the cron's period key.
    const periodCarriers = [closeOut.period, newRoom.period].filter(Boolean);
    expect(periodCarriers).toEqual(['2026-07']);

    expect(m.tx.tenancy.update).toHaveBeenCalledWith({
      where: { id: TENANCY_ID },
      data: { roomId: TARGET_ROOM_ID, monthlyRent: D(5000) },
    });
    expect(m.tx.roomTransfer.create).toHaveBeenCalledWith({
      data: expect.objectContaining({
        tenancyId: TENANCY_ID,
        fromRoomId: FROM_ROOM_ID,
        toRoomId: TARGET_ROOM_ID,
      }),
    });
    const auditArg = m.tx.auditLog.create.mock.calls[0][0].data;
    expect(auditArg.action).toBe('TRANSFER_TENANCY');
    expect(auditArg.metadata.createdBillIds).toHaveLength(2);

    expect(m.notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: TENANT_USER_ID,
        type: 'TENANCY_TRANSFERRED',
      }),
    );
    expect(result.createdBills).toHaveLength(2);
    expect(result.voidedBills).toHaveLength(0);
  });

  it('effective on the 1st of the period -> a single full bill, no close-out row', async () => {
    const m = buildMocks();
    const svc = await buildService(m);

    await svc.transfer(OWNER_ID, TENANCY_ID, { ...DTO, effectiveDate: '2026-07-01' });

    expect(m.tx.bill.create).toHaveBeenCalledTimes(1);
    const only = m.tx.bill.create.mock.calls[0][0].data;
    expect(only.description).not.toContain('close-out');
    expect(only.period).toBe('2026-07');
  });

  it('tenancy with no registered user -> no notification is sent', async () => {
    const m = buildMocks({ tenancy: makeTenancy({ userId: null }) });
    const svc = await buildService(m);

    await svc.transfer(OWNER_ID, TENANCY_ID, DTO);

    expect(m.notifications.create).not.toHaveBeenCalled();
  });
});

describe('TenanciesService.transfer() — a previously voided (waived) period', () => {
  it('respects the waiver: no replacement bills are issued', async () => {
    const m = buildMocks();
    m.tx.bill.findFirst
      .mockResolvedValueOnce(null) // no live bill
      .mockResolvedValueOnce({ id: 'voided-1' }); // anyRow: a voided row exists
    const svc = await buildService(m);

    const result = await svc.transfer(OWNER_ID, TENANCY_ID, DTO);

    expect(m.tx.bill.create).not.toHaveBeenCalled();
    expect(result.notes.join(' ')).toMatch(/previously voided \(waived\)/);
  });
});

describe('TenanciesService.transfer() — a live bill already exists for the period', () => {
  function liveBill(over: Partial<Record<string, unknown>> = {}) {
    return {
      id: 'live-bill-1',
      description: 'Rent for July 2026',
      payments: [],
      ...over,
    };
  }

  it('no accepted payments -> voids and reissues the prorated pair (clean swap)', async () => {
    const m = buildMocks();
    m.tx.bill.findFirst.mockResolvedValueOnce(liveBill());
    const svc = await buildService(m);

    const result = await svc.transfer(OWNER_ID, TENANCY_ID, DTO);

    expect(m.bills.voidBill).toHaveBeenCalledWith(
      OWNER_ID,
      'live-bill-1',
      { reason: 'Room transfer' },
      m.tx,
    );
    expect(m.tx.bill.create).toHaveBeenCalledTimes(2); // the replacement pair
    expect(result.voidedBills).toEqual([
      { id: 'live-bill-1', description: 'Rent for July 2026' },
    ]);
  });

  it('accepted payments + rent increase -> leaves the bill, issues a prorated adjustment', async () => {
    const m = buildMocks();
    m.tx.bill.findFirst.mockResolvedValueOnce(
      liveBill({ payments: [{ id: 'p1' }] }),
    );
    const svc = await buildService(m);

    const result = await svc.transfer(OWNER_ID, TENANCY_ID, {
      ...DTO,
      newRent: 6000,
    });

    expect(m.bills.voidBill).not.toHaveBeenCalled();
    expect(m.tx.bill.create).toHaveBeenCalledTimes(1);
    const adjustment = m.tx.bill.create.mock.calls[0][0].data;
    expect(adjustment.type).toBe('EXTRA');
    expect(adjustment.description).toContain('adjustment');
    expect(result.notes.join(' ')).toMatch(/already carries accepted payments/);
  });

  it('accepted payments + rent decrease -> no adjustment bill, notes the manual settlement', async () => {
    const m = buildMocks();
    m.tx.bill.findFirst.mockResolvedValueOnce(
      liveBill({ payments: [{ id: 'p1' }] }),
    );
    const svc = await buildService(m);

    const result = await svc.transfer(OWNER_ID, TENANCY_ID, {
      ...DTO,
      newRent: 4000,
    });

    expect(m.tx.bill.create).not.toHaveBeenCalled();
    expect(result.notes.join(' ')).toMatch(/settle the.*difference manually/);
  });

  it('accepted payments + unchanged rent -> left untouched note, nothing created', async () => {
    const m = buildMocks();
    m.tx.bill.findFirst.mockResolvedValueOnce(
      liveBill({ payments: [{ id: 'p1' }] }),
    );
    const svc = await buildService(m);

    const result = await svc.transfer(OWNER_ID, TENANCY_ID, DTO); // no newRent -> unchanged

    expect(m.tx.bill.create).not.toHaveBeenCalled();
    expect(result.notes.join(' ')).toMatch(/left untouched \(rent unchanged\)/);
  });
});

describe('TenanciesService.transfer() — future periods when the rent changes', () => {
  it('reissues an unpaid future bill at the new rent, preserving its period key', async () => {
    const m = buildMocks();
    m.tx.bill.findMany.mockResolvedValueOnce([
      {
        id: 'future-1',
        description: 'Rent for August 2026',
        period: '2026-08',
        dueDate: new Date('2026-08-05'),
        payments: [],
      },
    ]);
    const svc = await buildService(m);

    const result = await svc.transfer(OWNER_ID, TENANCY_ID, {
      ...DTO,
      newRent: 6000,
    });

    expect(m.bills.voidBill).toHaveBeenCalledWith(
      OWNER_ID,
      'future-1',
      { reason: 'Room transfer — reissued at the new rent' },
      m.tx,
    );
    const reissued = m.tx.bill.create.mock.calls.find(
      (c) => c[0].data.period === '2026-08',
    )?.[0].data;
    expect(reissued.amount.equals(D(6000))).toBe(true);
    expect(result.voidedBills.map((b: { id: string }) => b.id)).toContain(
      'future-1',
    );
  });

  it('leaves a future bill with accepted payments alone and notes it', async () => {
    const m = buildMocks();
    m.tx.bill.findMany.mockResolvedValueOnce([
      {
        id: 'future-2',
        description: 'Rent for September 2026',
        period: '2026-09',
        dueDate: new Date('2026-09-05'),
        payments: [{ id: 'p1' }],
      },
    ]);
    const svc = await buildService(m);

    const result = await svc.transfer(OWNER_ID, TENANCY_ID, {
      ...DTO,
      newRent: 6000,
    });

    expect(m.bills.voidBill).not.toHaveBeenCalledWith(
      OWNER_ID,
      'future-2',
      expect.anything(),
      expect.anything(),
    );
    expect(result.notes.join(' ')).toContain('Rent for September 2026');
    expect(result.notes.join(' ')).toMatch(/left at the old amount/);
  });
});

describe('TenanciesService.transfer() — scheduled one period ahead', () => {
  it('pre-issues the still-unbilled current period at the OLD rent', async () => {
    const m = buildMocks();
    const svc = await buildService(m);

    const result = await svc.transfer(OWNER_ID, TENANCY_ID, {
      roomId: TARGET_ROOM_ID,
      effectiveDate: '2026-08-15', // one period ahead of "today" (July)
      newRent: 6000,
    });

    const preIssued = m.tx.bill.create.mock.calls.find(
      (c) => c[0].data.period === '2026-07',
    )?.[0].data;
    expect(preIssued).toBeDefined();
    expect(preIssued.amount.equals(D(5000))).toBe(true); // old rent
    expect(result.notes.join(' ')).toMatch(
      /current period was billed at the old rent ahead of the scheduled transfer/,
    );
  });
});
