import { BadRequestException, NotFoundException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Role, Tier, UpgradeRequestStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { StatementsService } from '../statements/statements.service';
import { AdminService } from './admin.service';

const OWNER_ID = 'owner-uuid';
const REQUEST_ID = 'request-uuid';
const ACTOR_ID = 'admin-uuid';

/**
 * Build the service over a Prisma mock. An `auditLog.create` stub is always
 * provided so the fire-and-forget audit write never throws; StatementsService
 * is stubbed since these specs don't exercise the SOA path.
 */
async function buildService(prismaMock: {
  user?: object;
  upgradeRequest?: object;
  auditLog?: object;
  refreshToken?: object;
  $transaction?: unknown;
}): Promise<AdminService> {
  const prisma = {
    auditLog: { create: jest.fn().mockResolvedValue({}) },
    refreshToken: { deleteMany: jest.fn().mockResolvedValue({}) },
    ...prismaMock,
  };
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      AdminService,
      { provide: PrismaService, useValue: prisma },
      { provide: StatementsService, useValue: { buildStatement: jest.fn() } },
    ],
  }).compile();
  return module.get<AdminService>(AdminService);
}

describe('AdminService.setSubscription', () => {
  it('throws BadRequest when neither tier nor tierPaidThru is given', async () => {
    const update = jest.fn();
    const svc = await buildService({ user: { update } });

    await expect(svc.setSubscription(OWNER_ID, {}, ACTOR_ID)).rejects.toThrow(
      BadRequestException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('throws NotFound when the id is not an owner', async () => {
    const update = jest.fn();
    const findFirst = jest.fn().mockResolvedValue(null);
    const svc = await buildService({ user: { findFirst, update } });

    await expect(
      svc.setSubscription(OWNER_ID, { tier: Tier.STANDARD }, ACTOR_ID),
    ).rejects.toThrow(NotFoundException);
    expect(update).not.toHaveBeenCalled();
  });

  it('sets the tier, converts paid-through to a Date, and records an audit', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const update = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      user: { findFirst, update },
      auditLog: { create },
    });

    await svc.setSubscription(
      OWNER_ID,
      { tier: Tier.PRO, tierPaidThru: '2026-12-31' },
      ACTOR_ID,
    );

    const data = update.mock.calls[0][0].data;
    expect(data.tier).toBe(Tier.PRO);
    expect(data.tierPaidThru).toBeInstanceOf(Date);
    expect((data.tierPaidThru as Date).toISOString()).toBe(
      '2026-12-31T00:00:00.000Z',
    );
    expect(create.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'SET_TIER',
      targetType: 'User',
      targetId: OWNER_ID,
    });
  });

  it('passes null through to clear the date and leaves tier undefined', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const update = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const svc = await buildService({ user: { findFirst, update } });

    await svc.setSubscription(OWNER_ID, { tierPaidThru: null }, ACTOR_ID);

    const data = update.mock.calls[0][0].data;
    expect(data.tierPaidThru).toBeNull();
    expect(data.tier).toBeUndefined();
  });
});

describe('AdminService.setActive', () => {
  it('suspends, kills sessions, and records a SET_ACTIVE audit', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const update = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const deleteMany = jest.fn().mockResolvedValue({});
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      user: { findFirst, update },
      refreshToken: { deleteMany },
      auditLog: { create },
    });

    await svc.setActive(OWNER_ID, false, ACTOR_ID);

    expect(deleteMany).toHaveBeenCalled();
    expect(create.mock.calls[0][0].data).toMatchObject({
      action: 'SET_ACTIVE',
      targetId: OWNER_ID,
      metadata: { active: false },
    });
  });
});

describe('AdminService.listOwners', () => {
  it('paginates with defaults and returns total', async () => {
    const findMany = jest.fn().mockResolvedValue([{ id: OWNER_ID }]);
    const count = jest.fn().mockResolvedValue(1);
    const $transaction = jest.fn((ops: Promise<unknown>[]) => Promise.all(ops));
    const svc = await buildService({
      user: { findMany, count },
      $transaction,
    });

    const res = await svc.listOwners();

    expect(findMany.mock.calls[0][0]).toMatchObject({ skip: 0, take: 20 });
    expect(res).toEqual({ data: [{ id: OWNER_ID }], total: 1, page: 1, limit: 20 });
  });

  it('builds a case-insensitive name/email search and offsets by page', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const count = jest.fn().mockResolvedValue(0);
    const $transaction = jest.fn((ops: Promise<unknown>[]) => Promise.all(ops));
    const svc = await buildService({
      user: { findMany, count },
      $transaction,
    });

    await svc.listOwners({ search: 'juan', page: 3, limit: 10 });

    const args = findMany.mock.calls[0][0];
    expect(args).toMatchObject({ skip: 20, take: 10 });
    expect(args.where.OR).toEqual([
      { name: { contains: 'juan', mode: 'insensitive' } },
      { email: { contains: 'juan', mode: 'insensitive' } },
    ]);
  });
});

describe('AdminService.listAuditLogs', () => {
  it('filters by targetId when given and paginates newest-first', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const count = jest.fn().mockResolvedValue(0);
    const $transaction = jest.fn((ops: Promise<unknown>[]) => Promise.all(ops));
    const svc = await buildService({
      auditLog: { findMany, count, create: jest.fn() },
      $transaction,
    });

    await svc.listAuditLogs({ targetId: OWNER_ID, page: 2, limit: 25 });

    const args = findMany.mock.calls[0][0];
    expect(args.where).toEqual({ targetId: OWNER_ID });
    expect(args).toMatchObject({ skip: 25, take: 25 });
    expect(args.orderBy).toEqual({ createdAt: 'desc' });
  });
});

describe('AdminService.listOverdueOwners', () => {
  it('filters to paid tiers that are unpaid or past due', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ user: { findMany } });

    await svc.listOverdueOwners();

    const where = findMany.mock.calls[0][0].where;
    expect(where.tier).toEqual({ not: Tier.FREE });
    expect(where.OR[0]).toEqual({ tierPaidThru: null });
    expect(where.OR[1].tierPaidThru.lt).toBeInstanceOf(Date);
  });
});

describe('AdminService.listUpgradeRequests', () => {
  it('filters by status when given', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ upgradeRequest: { findMany } });

    await svc.listUpgradeRequests(UpgradeRequestStatus.PENDING);

    expect(findMany.mock.calls[0][0].where).toEqual({
      status: UpgradeRequestStatus.PENDING,
    });
  });

  it('omits the filter when no status is given (lists all)', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ upgradeRequest: { findMany } });

    await svc.listUpgradeRequests();

    expect(findMany.mock.calls[0][0].where).toBeUndefined();
  });
});

describe('AdminService.handleUpgradeRequest', () => {
  it('throws NotFound when the request does not exist', async () => {
    const findUnique = jest.fn().mockResolvedValue(null);
    const update = jest.fn();
    const svc = await buildService({
      upgradeRequest: { findUnique, update },
    });

    await expect(
      svc.handleUpgradeRequest(REQUEST_ID, ACTOR_ID),
    ).rejects.toThrow(NotFoundException);
    expect(update).not.toHaveBeenCalled();
  });

  it('marks the request HANDLED and records an audit', async () => {
    const findUnique = jest
      .fn()
      .mockResolvedValue({ id: REQUEST_ID, ownerId: OWNER_ID });
    const update = jest.fn().mockResolvedValue({ id: REQUEST_ID });
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      upgradeRequest: { findUnique, update },
      auditLog: { create },
    });

    await svc.handleUpgradeRequest(REQUEST_ID, ACTOR_ID);

    expect(update.mock.calls[0][0].data).toEqual({
      status: UpgradeRequestStatus.HANDLED,
    });
    expect(create.mock.calls[0][0].data).toMatchObject({
      action: 'HANDLE_UPGRADE_REQUEST',
      targetType: 'UpgradeRequest',
      targetId: REQUEST_ID,
    });
  });
});

describe('AdminService.getTenancySoa', () => {
  it('delegates to StatementsService with an ADMIN viewer', async () => {
    const buildStatement = jest.fn().mockResolvedValue({ ok: true });
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        AdminService,
        { provide: PrismaService, useValue: { auditLog: { create: jest.fn() } } },
        { provide: StatementsService, useValue: { buildStatement } },
      ],
    }).compile();
    const svc = module.get<AdminService>(AdminService);

    await svc.getTenancySoa(ACTOR_ID, 'tenancy-1', '2026-01-01', '2026-06-30');

    expect(buildStatement).toHaveBeenCalledWith(
      { id: ACTOR_ID, role: Role.ADMIN },
      'tenancy-1',
      '2026-01-01',
      '2026-06-30',
    );
  });
});
