import {
  BadRequestException,
  ConflictException,
  NotFoundException,
} from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import {
  OrderStatus,
  PaymentStatus,
  Prisma,
  Role,
  TenancyStatus,
  Tier,
  UpgradeRequestStatus,
} from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { StatementsService } from '../statements/statements.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { AdminService } from './admin.service';
import {
  OwnerSortField,
  OwnerStatusFilter,
  SortOrder,
  WaitlistStatusFilter,
} from './dto/admin.dto';

const OWNER_ID = 'owner-uuid';
const REQUEST_ID = 'request-uuid';
const ACTOR_ID = 'admin-uuid';
const ADMIN_ID = 'other-admin-uuid';

/**
 * Build the service over a Prisma mock. An `auditLog.create` stub is always
 * provided so the fire-and-forget audit write never throws; StatementsService
 * is stubbed since these specs don't exercise the SOA path.
 */
async function buildService(
  prismaMock: {
    user?: object;
    upgradeRequest?: object;
    waitlistLead?: object;
    auditLog?: object;
    refreshToken?: object;
    boardingHouse?: object;
    paymentSubmission?: object;
    tenancy?: object;
    bill?: object;
    order?: object;
    inviteCode?: object;
    $queryRaw?: unknown;
    $transaction?: unknown;
  },
  subscriptionMock?: object,
): Promise<AdminService> {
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
      {
        provide: SubscriptionService,
        // Only setSubscription's downgrade path calls this — unused by most specs.
        useValue: subscriptionMock ?? { autoLockOverCap: jest.fn() },
      },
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
  function ownersPrisma(rows: unknown[] = [], total = rows.length) {
    const findMany = jest.fn().mockResolvedValue(rows);
    const count = jest.fn().mockResolvedValue(total);
    const $transaction = jest.fn((ops: Promise<unknown>[]) => Promise.all(ops));
    return { findMany, count, $transaction };
  }

  it('paginates with defaults (newest first) and returns total', async () => {
    const { findMany, count, $transaction } = ownersPrisma([{ id: OWNER_ID }]);
    const svc = await buildService({
      user: { findMany, count },
      $transaction,
    });

    const res = await svc.listOwners();

    expect(findMany.mock.calls[0][0]).toMatchObject({ skip: 0, take: 20 });
    // No sort/order in the query → createdAt desc.
    expect(findMany.mock.calls[0][0].orderBy).toEqual([{ createdAt: 'desc' }]);
    expect(res).toEqual({
      data: [{ id: OWNER_ID }],
      total: 1,
      page: 1,
      limit: 20,
    });
  });

  it('builds a case-insensitive name/email search and offsets by page', async () => {
    const { findMany, count, $transaction } = ownersPrisma();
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

  it('maps status=ACTIVE/SUSPENDED to the active flag (both list and count)', async () => {
    const { findMany, count, $transaction } = ownersPrisma();
    const svc = await buildService({
      user: { findMany, count },
      $transaction,
    });

    await svc.listOwners({ status: OwnerStatusFilter.SUSPENDED });
    expect(findMany.mock.calls[0][0].where).toMatchObject({
      role: Role.OWNER,
      active: false,
    });
    expect(count.mock.calls[0][0].where).toMatchObject({ active: false });

    await svc.listOwners({ status: OwnerStatusFilter.ACTIVE });
    expect(findMany.mock.calls[1][0].where).toMatchObject({ active: true });
  });

  it('filters by tier and leaves active unconstrained when status is absent', async () => {
    const { findMany, count, $transaction } = ownersPrisma();
    const svc = await buildService({
      user: { findMany, count },
      $transaction,
    });

    await svc.listOwners({ tier: Tier.PRO });

    const where = findMany.mock.calls[0][0].where;
    expect(where.tier).toBe(Tier.PRO);
    expect(where.active).toBeUndefined();
  });

  it('sorts by the requested column with a createdAt tiebreak on non-unique keys', async () => {
    const { findMany, count, $transaction } = ownersPrisma();
    const svc = await buildService({
      user: { findMany, count },
      $transaction,
    });

    await svc.listOwners({ sort: OwnerSortField.name, order: SortOrder.asc });
    expect(findMany.mock.calls[0][0].orderBy).toEqual([
      { name: 'asc' },
      { createdAt: 'desc' },
    ]);

    await svc.listOwners({ sort: OwnerSortField.tier, order: SortOrder.desc });
    expect(findMany.mock.calls[1][0].orderBy).toEqual([
      { tier: 'desc' },
      { createdAt: 'desc' },
    ]);

    // createdAt is unique enough — no tiebreak needed.
    await svc.listOwners({
      sort: OwnerSortField.createdAt,
      order: SortOrder.asc,
    });
    expect(findMany.mock.calls[2][0].orderBy).toEqual([{ createdAt: 'asc' }]);
  });
});

describe('AdminService.createOwner', () => {
  it('409s when the email is already registered', async () => {
    const findUnique = jest.fn().mockResolvedValue({ id: 'someone' });
    const create = jest.fn();
    const svc = await buildService({ user: { findUnique, create } });

    await expect(
      svc.createOwner({ name: 'Juan', email: 'Taken@Example.com' }, ACTOR_ID),
    ).rejects.toThrow(ConflictException);
    // Lookup is on the normalized (lower-cased) email.
    expect(findUnique).toHaveBeenCalledWith({
      where: { email: 'taken@example.com' },
    });
    expect(create).not.toHaveBeenCalled();
  });

  it('creates the owner, returns the one-time password and records a CREATE_OWNER audit', async () => {
    const findUnique = jest.fn().mockResolvedValue(null);
    const create = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const auditCreate = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      user: { findUnique, create },
      auditLog: { create: auditCreate },
    });

    const res = await svc.createOwner(
      { name: 'Juan', email: 'New@Example.com', phone: '0917' },
      ACTOR_ID,
    );

    expect(create.mock.calls[0][0].data).toMatchObject({
      role: Role.OWNER,
      email: 'new@example.com',
      name: 'Juan',
      phone: '0917',
      // Admin-issued temp password → the owner must rotate it on first login.
      mustChangePassword: true,
    });
    expect(res.owner).toEqual({ id: OWNER_ID });
    expect(typeof res.temporaryPassword).toBe('string');
    expect(res.temporaryPassword.length).toBeGreaterThan(0);
    expect(auditCreate.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'CREATE_OWNER',
      targetType: 'User',
      targetId: OWNER_ID,
      metadata: { email: 'new@example.com' },
    });
  });
});

describe('AdminService.resetPassword', () => {
  it('404s when the id is not an OWNER-role user', async () => {
    const findFirst = jest.fn().mockResolvedValue(null);
    const update = jest.fn();
    const svc = await buildService({ user: { findFirst, update } });

    await expect(svc.resetPassword(OWNER_ID, ACTOR_ID)).rejects.toThrow(
      NotFoundException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('re-rolls the password, flags mustChangePassword, kills sessions and audits RESET_PASSWORD', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const update = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const deleteMany = jest.fn().mockResolvedValue({ count: 2 });
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      user: { findFirst, update },
      refreshToken: { deleteMany },
      auditLog: { create },
    });

    const res = await svc.resetPassword(OWNER_ID, ACTOR_ID);

    const data = update.mock.calls[0][0].data;
    expect(typeof data.passwordHash).toBe('string');
    // The temp password must be rotated by the owner on next login.
    expect(data.mustChangePassword).toBe(true);
    expect(deleteMany).toHaveBeenCalledWith({ where: { userId: OWNER_ID } });
    expect(create.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'RESET_PASSWORD',
      targetType: 'User',
      targetId: OWNER_ID,
    });
    expect(res.ownerId).toBe(OWNER_ID);
    expect(typeof res.temporaryPassword).toBe('string');
    expect(res.temporaryPassword.length).toBeGreaterThan(0);
  });
});

describe('AdminService.updateOwner', () => {
  it('404s when the id is not an OWNER-role user', async () => {
    const findFirst = jest.fn().mockResolvedValue(null);
    const update = jest.fn();
    const svc = await buildService({ user: { findFirst, update } });

    await expect(
      svc.updateOwner(OWNER_ID, { name: 'X' }, ACTOR_ID),
    ).rejects.toThrow(NotFoundException);
    expect(update).not.toHaveBeenCalled();
  });

  it('updates the sent fields (email lower-cased), returns the list-row shape and audits UPDATE_OWNER', async () => {
    const row = {
      id: OWNER_ID,
      name: 'New Name',
      email: 'new@example.com',
      phone: '0917',
      active: true,
      tier: Tier.FREE,
      tierPaidThru: null,
      createdAt: new Date(),
      _count: { houses: 2 },
    };
    const findFirst = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const update = jest.fn().mockResolvedValue(row);
    const auditCreate = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      user: { findFirst, update },
      auditLog: { create: auditCreate },
    });

    const res = await svc.updateOwner(
      OWNER_ID,
      { name: 'New Name', email: 'New@Example.com' },
      ACTOR_ID,
    );

    const args = update.mock.calls[0][0];
    expect(args.where).toEqual({ id: OWNER_ID });
    expect(args.data).toEqual({
      name: 'New Name',
      email: 'new@example.com',
      phone: undefined,
    });
    // Same select as the owners list — including the house count.
    expect(args.select).toMatchObject({ _count: { select: { houses: true } } });
    expect(res).toBe(row);
    expect(auditCreate.mock.calls[0][0].data).toMatchObject({
      action: 'UPDATE_OWNER',
      targetId: OWNER_ID,
      // Only the sent fields are audited — no phantom phone-clear.
      metadata: { name: 'New Name', email: 'new@example.com' },
    });
  });

  it('phone: null clears the phone and is audited as null', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const update = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const auditCreate = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      user: { findFirst, update },
      auditLog: { create: auditCreate },
    });

    await svc.updateOwner(OWNER_ID, { phone: null }, ACTOR_ID);

    expect(update.mock.calls[0][0].data).toEqual({
      name: undefined,
      email: undefined,
      phone: null,
    });
    expect(auditCreate.mock.calls[0][0].data.metadata).toEqual({ phone: null });
  });

  it('maps the email unique-constraint violation (P2002) to 409', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const update = jest.fn().mockRejectedValue(
      new Prisma.PrismaClientKnownRequestError('Unique constraint failed', {
        code: 'P2002',
        clientVersion: 'test',
      }),
    );
    const svc = await buildService({ user: { findFirst, update } });

    await expect(
      svc.updateOwner(OWNER_ID, { email: 'taken@example.com' }, ACTOR_ID),
    ).rejects.toThrow(new ConflictException('Email is already registered'));
  });

  it('rethrows non-P2002 database errors untouched', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const update = jest.fn().mockRejectedValue(new Error('connection lost'));
    const svc = await buildService({ user: { findFirst, update } });

    await expect(
      svc.updateOwner(OWNER_ID, { name: 'X' }, ACTOR_ID),
    ).rejects.toThrow('connection lost');
  });
});

describe('AdminService.listAuditLogs', () => {
  it('filters by targetId when given and paginates newest-first', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const count = jest.fn().mockResolvedValue(0);
    const $transaction = jest.fn((ops: Promise<unknown>[]) => Promise.all(ops));
    const userFindMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({
      auditLog: { findMany, count, create: jest.fn() },
      user: { findMany: userFindMany },
      $transaction,
    });

    await svc.listAuditLogs({ targetId: OWNER_ID, page: 2, limit: 25 });

    const args = findMany.mock.calls[0][0];
    expect(args.where).toEqual({ targetId: OWNER_ID });
    expect(args).toMatchObject({ skip: 25, take: 25 });
    expect(args.orderBy).toEqual({ createdAt: 'desc' });
    // No rows → no actor lookup round-trip.
    expect(userFindMany).not.toHaveBeenCalled();
  });

  it('resolves each actorId to { id, name, email }; a deleted actor becomes null', async () => {
    const logs = [
      { id: 'log-1', actorId: ACTOR_ID, action: 'SET_TIER' },
      { id: 'log-2', actorId: 'gone-admin', action: 'SET_ACTIVE' },
      { id: 'log-3', actorId: ACTOR_ID, action: 'RESET_PASSWORD' },
    ];
    const actor = { id: ACTOR_ID, name: 'Root Admin', email: 'root@stayna.ph' };
    const findMany = jest.fn().mockResolvedValue(logs);
    const count = jest.fn().mockResolvedValue(3);
    const userFindMany = jest.fn().mockResolvedValue([actor]);
    const $transaction = jest.fn((ops: Promise<unknown>[]) => Promise.all(ops));
    const svc = await buildService({
      auditLog: { findMany, count, create: jest.fn() },
      user: { findMany: userFindMany },
      $transaction,
    });

    const res = await svc.listAuditLogs();

    // One batched lookup over the DISTINCT actor ids, selecting only id/name/email.
    expect(userFindMany).toHaveBeenCalledTimes(1);
    expect(userFindMany).toHaveBeenCalledWith({
      where: { id: { in: [ACTOR_ID, 'gone-admin'] } },
      select: { id: true, name: true, email: true },
    });
    expect(res.data).toEqual([
      { ...logs[0], actor },
      { ...logs[1], actor: null },
      { ...logs[2], actor },
    ]);
    expect(res.total).toBe(3);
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

describe('AdminService.listWaitlistLeads', () => {
  const LEAD_ID = 'lead-uuid';

  function waitlistPrisma(rows: unknown[] = [], total = rows.length) {
    const findMany = jest.fn().mockResolvedValue(rows);
    const count = jest.fn().mockResolvedValue(total);
    const $transaction = jest.fn((ops: Promise<unknown>[]) => Promise.all(ops));
    return { findMany, count, $transaction };
  }

  it('defaults to PENDING (handledAt null), newest first, page 1 / limit 20', async () => {
    const { findMany, count, $transaction } = waitlistPrisma([
      { id: LEAD_ID },
    ]);
    const svc = await buildService({
      waitlistLead: { findMany, count },
      $transaction,
    });

    const res = await svc.listWaitlistLeads();

    const args = findMany.mock.calls[0][0];
    expect(args.where).toEqual({ handledAt: null });
    expect(args).toMatchObject({ skip: 0, take: 20 });
    expect(args.orderBy).toEqual({ createdAt: 'desc' });
    // The count uses the same filter so total matches the page's universe.
    expect(count.mock.calls[0][0].where).toEqual({ handledAt: null });
    expect(res).toEqual({
      data: [{ id: LEAD_ID }],
      total: 1,
      page: 1,
      limit: 20,
    });
  });

  it('HANDLED filters to non-null handledAt; ALL drops the filter', async () => {
    const { findMany, count, $transaction } = waitlistPrisma();
    const svc = await buildService({
      waitlistLead: { findMany, count },
      $transaction,
    });

    await svc.listWaitlistLeads({ status: WaitlistStatusFilter.HANDLED });
    expect(findMany.mock.calls[0][0].where).toEqual({
      handledAt: { not: null },
    });

    await svc.listWaitlistLeads({ status: WaitlistStatusFilter.ALL });
    expect(findMany.mock.calls[1][0].where).toEqual({});
    expect(count.mock.calls[1][0].where).toEqual({});
  });

  it('offsets by page and honours the (DTO-capped) limit', async () => {
    const { findMany, count, $transaction } = waitlistPrisma();
    const svc = await buildService({
      waitlistLead: { findMany, count },
      $transaction,
    });

    await svc.listWaitlistLeads({ page: 3, limit: 10 });

    expect(findMany.mock.calls[0][0]).toMatchObject({ skip: 20, take: 10 });
  });
});

describe('AdminService.handleWaitlistLead', () => {
  const LEAD_ID = 'lead-uuid';

  it('throws NotFound when the lead does not exist', async () => {
    const findUnique = jest.fn().mockResolvedValue(null);
    const update = jest.fn();
    const svc = await buildService({
      waitlistLead: { findUnique, update },
    });

    await expect(svc.handleWaitlistLead(LEAD_ID, ACTOR_ID)).rejects.toThrow(
      NotFoundException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('sets handledAt to now and records a HANDLE_WAITLIST_LEAD audit', async () => {
    const lead = { id: LEAD_ID, email: 'lead@example.com', handledAt: null };
    const findUnique = jest.fn().mockResolvedValue(lead);
    const update = jest
      .fn()
      .mockResolvedValue({ ...lead, handledAt: new Date() });
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      waitlistLead: { findUnique, update },
      auditLog: { create },
    });

    const res = await svc.handleWaitlistLead(LEAD_ID, ACTOR_ID);

    const args = update.mock.calls[0][0];
    expect(args.where).toEqual({ id: LEAD_ID });
    expect(args.data.handledAt).toBeInstanceOf(Date);
    expect(res.handledAt).toBeInstanceOf(Date);
    expect(create.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'HANDLE_WAITLIST_LEAD',
      targetType: 'WaitlistLead',
      targetId: LEAD_ID,
      metadata: { email: 'lead@example.com' },
    });
  });

  it('is idempotent: an already-handled lead is returned unchanged with no update or audit', async () => {
    const handledAt = new Date('2026-07-01T00:00:00.000Z');
    const lead = { id: LEAD_ID, email: 'lead@example.com', handledAt };
    const findUnique = jest.fn().mockResolvedValue(lead);
    const update = jest.fn();
    const create = jest.fn();
    const svc = await buildService({
      waitlistLead: { findUnique, update },
      auditLog: { create },
    });

    const res = await svc.handleWaitlistLead(LEAD_ID, ACTOR_ID);

    expect(res).toBe(lead);
    expect(res.handledAt).toBe(handledAt);
    expect(update).not.toHaveBeenCalled();
    expect(create).not.toHaveBeenCalled();
  });
});

describe('AdminService.getStats', () => {
  it('aggregates all seven KPI counts in one transaction (no row downloads)', async () => {
    const userCount = jest.fn().mockResolvedValueOnce(4).mockResolvedValueOnce(25);
    const houseCount = jest.fn().mockResolvedValue(7);
    const tenancyCount = jest.fn().mockResolvedValue(19);
    const billCount = jest.fn().mockResolvedValue(12);
    const queryRaw = jest.fn().mockResolvedValue([{ count: 3 }]);
    const upgradeCount = jest.fn().mockResolvedValue(2);
    const $transaction = jest.fn((ops: Promise<number>[]) => Promise.all(ops));
    const svc = await buildService({
      user: { count: userCount },
      boardingHouse: { count: houseCount },
      tenancy: { count: tenancyCount },
      bill: { count: billCount },
      upgradeRequest: { count: upgradeCount },
      $queryRaw: queryRaw,
      $transaction,
    });

    const res = await svc.getStats();

    // Exactly the shape the admin console codes against.
    expect(res).toEqual({
      owners: 4,
      houses: 7,
      tenants: 25,
      activeTenancies: 19,
      unpaidBills: 12,
      overdueBills: 3,
      pendingUpgradeRequests: 2,
    });
    expect($transaction).toHaveBeenCalledTimes(1);
    expect(userCount.mock.calls[0][0].where).toEqual({ role: Role.OWNER });
    expect(userCount.mock.calls[1][0].where).toEqual({ role: Role.TENANT });
    expect(tenancyCount.mock.calls[0][0].where).toEqual({
      status: TenancyStatus.ACTIVE,
    });
    expect(upgradeCount.mock.calls[0][0].where).toEqual({
      status: UpgradeRequestStatus.PENDING,
    });
  });

  it('bill counts cover live bills without any ACCEPTED payment; overdue respects the tenancy grace period', async () => {
    const billCount = jest.fn().mockResolvedValue(0);
    const queryRaw = jest.fn().mockResolvedValue([{ count: 0 }]);
    const zero = jest.fn().mockResolvedValue(0);
    const $transaction = jest.fn((ops: Promise<number>[]) => Promise.all(ops));
    const svc = await buildService({
      user: { count: zero },
      boardingHouse: { count: zero },
      tenancy: { count: zero },
      bill: { count: billCount },
      upgradeRequest: { count: zero },
      $queryRaw: queryRaw,
      $transaction,
    });

    await svc.getStats();

    const unpaidWhere = billCount.mock.calls[0][0].where;
    expect(unpaidWhere).toEqual({
      voidedAt: null,
      payments: { none: { status: PaymentStatus.ACCEPTED } },
    });
    // Overdue is counted in SQL so the tenancy's grace period can shift the
    // threshold (dueDate + graceDays < Manila today) — a bill due today or
    // still inside grace is NOT overdue, matching the derived bill-status rule.
    const [strings, ...values] = queryRaw.mock.calls[0];
    const sql = (strings as TemplateStringsArray).join('?');
    expect(sql).toContain('NOT EXISTS');
    expect(sql).toContain('b."dueDate" + t."graceDays" <');
    expect(values[0]).toBe(PaymentStatus.ACCEPTED);
    const today = values[1] as Date;
    expect(today).toBeInstanceOf(Date);
    expect(today.getUTCHours()).toBe(0);
    expect(today.getUTCMinutes()).toBe(0);
  });
});

describe('AdminService.lookupInviteCode', () => {
  const INVITE_ID = 'invite-uuid';

  const inviteRow = (overrides: object = {}) => ({
    id: INVITE_ID,
    code: 'AB12CD34',
    tenancyId: 'tenancy-1',
    expiresAt: new Date(Date.now() + 60 * 60 * 1000),
    usedAt: null,
    createdAt: new Date(),
    tenancy: {
      id: 'tenancy-1',
      tenantName: 'Maria',
      status: TenancyStatus.INVITED,
      room: {
        id: 'room-1',
        name: 'Room A',
        house: {
          id: 'house-1',
          name: 'Casa Uno',
          owner: { id: OWNER_ID, name: 'Juan', email: 'juan@example.com' },
        },
      },
    },
    ...overrides,
  });

  it('404s for an unknown code', async () => {
    const findUnique = jest.fn().mockResolvedValue(null);
    const svc = await buildService({ inviteCode: { findUnique } });

    await expect(svc.lookupInviteCode('nope')).rejects.toThrow(
      NotFoundException,
    );
  });

  it('normalizes the code like registration (trim + upper-case) before lookup', async () => {
    const findUnique = jest.fn().mockResolvedValue(inviteRow());
    const svc = await buildService({ inviteCode: { findUnique } });

    await svc.lookupInviteCode('  ab12cd34 ');

    expect(findUnique.mock.calls[0][0].where).toEqual({ code: 'AB12CD34' });
  });

  it('returns the row with tenancy → house → owner context and derives ACTIVE', async () => {
    const row = inviteRow();
    const findUnique = jest.fn().mockResolvedValue(row);
    const svc = await buildService({ inviteCode: { findUnique } });

    const res = await svc.lookupInviteCode('AB12CD34');

    expect(res).toEqual({ ...row, status: 'ACTIVE' });
    expect(res.tenancy.room.house.owner.email).toBe('juan@example.com');
  });

  it('derives USED for a consumed code and EXPIRED past expiry', async () => {
    const used = inviteRow({ usedAt: new Date() });
    const expired = inviteRow({ expiresAt: new Date(Date.now() - 1000) });
    const findUnique = jest
      .fn()
      .mockResolvedValueOnce(used)
      .mockResolvedValueOnce(expired);
    const svc = await buildService({ inviteCode: { findUnique } });

    expect((await svc.lookupInviteCode('AB12CD34')).status).toBe('USED');
    expect((await svc.lookupInviteCode('AB12CD34')).status).toBe('EXPIRED');
  });
});

describe('AdminService.voidInviteCode', () => {
  const INVITE_ID = 'invite-uuid';

  const inviteRow = (overrides: object = {}) => ({
    id: INVITE_ID,
    code: 'AB12CD34',
    usedAt: null,
    tenancyId: 'tenancy-1',
    ...overrides,
  });

  it('404s for an unknown id', async () => {
    const findUnique = jest.fn().mockResolvedValue(null);
    const updateMany = jest.fn();
    const svc = await buildService({
      inviteCode: { findUnique, updateMany },
    });

    await expect(svc.voidInviteCode(INVITE_ID, ACTOR_ID)).rejects.toThrow(
      NotFoundException,
    );
    expect(updateMany).not.toHaveBeenCalled();
  });

  it('409s when the code was already used — the tenancy is bound to a real account', async () => {
    const findUnique = jest
      .fn()
      .mockResolvedValue(inviteRow({ usedAt: new Date() }));
    const updateMany = jest.fn();
    const svc = await buildService({
      inviteCode: { findUnique, updateMany },
    });

    await expect(svc.voidInviteCode(INVITE_ID, ACTOR_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(updateMany).not.toHaveBeenCalled();
  });

  it('race: a registration consumed the code between check and write → 409, no audit', async () => {
    const findUnique = jest.fn().mockResolvedValue(inviteRow());
    const updateMany = jest.fn().mockResolvedValue({ count: 0 });
    const auditCreate = jest.fn();
    const svc = await buildService({
      inviteCode: { findUnique, updateMany },
      auditLog: { create: auditCreate },
    });

    await expect(svc.voidInviteCode(INVITE_ID, ACTOR_ID)).rejects.toThrow(
      new ConflictException('Invite code has already been used'),
    );
    expect(auditCreate).not.toHaveBeenCalled();
  });

  it('voids an unused code by expiring it now (conditional on usedAt null) and audits VOID_INVITE_CODE', async () => {
    const findUnique = jest.fn().mockResolvedValue(inviteRow());
    const updateMany = jest.fn().mockResolvedValue({ count: 1 });
    const auditCreate = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      inviteCode: { findUnique, updateMany },
      auditLog: { create: auditCreate },
    });

    const res = await svc.voidInviteCode(INVITE_ID, ACTOR_ID);

    const args = updateMany.mock.calls[0][0];
    // Conditional write: only an UNUSED code can be voided, even under race.
    expect(args.where).toEqual({ id: INVITE_ID, usedAt: null });
    expect(args.data.expiresAt).toBeInstanceOf(Date);
    expect((args.data.expiresAt as Date).getTime()).toBeLessThanOrEqual(
      Date.now(),
    );
    expect(auditCreate.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'VOID_INVITE_CODE',
      targetType: 'InviteCode',
      targetId: INVITE_ID,
      metadata: { code: 'AB12CD34', tenancyId: 'tenancy-1' },
    });
    expect(res).toEqual({
      id: INVITE_ID,
      code: 'AB12CD34',
      voidedAt: args.data.expiresAt as Date,
    });
  });
});

describe('AdminService.getOwnerDetail', () => {
  const D = (v: number) => new Prisma.Decimal(v);
  const OWNER_ROW = {
    id: OWNER_ID,
    name: 'Owner',
    email: 'owner@example.com',
    phone: null,
    active: true,
    tier: Tier.PRO,
    tierPaidThru: null,
    createdAt: new Date('2026-01-01T00:00:00.000Z'),
    _count: { houses: 2 },
  };

  it('builds the payments summary from a status GROUP BY (no row downloads)', async () => {
    const groupBy = jest.fn().mockResolvedValue([
      {
        status: PaymentStatus.ACCEPTED,
        _count: { _all: 3 },
        _sum: { amount: D(7500) },
      },
      {
        status: PaymentStatus.PENDING,
        _count: { _all: 1 },
        _sum: { amount: D(2000) },
      },
    ]);
    const svc = await buildService({
      user: { findFirst: jest.fn().mockResolvedValue(OWNER_ROW) },
      boardingHouse: { findMany: jest.fn().mockResolvedValue([]) },
      paymentSubmission: { groupBy },
    });

    const res = await svc.getOwnerDetail(OWNER_ID);

    expect(res.owner.houseCount).toBe(2);
    expect(res.houses).toEqual([]);
    expect(res.paymentsSummary).toEqual({
      pending: { count: 1, total: '2000.00' },
      accepted: { count: 3, total: '7500.00' },
      rejected: { count: 0, total: '0.00' },
      total: { count: 4, total: '9500.00' },
    });
    expect(groupBy).toHaveBeenCalledWith(
      expect.objectContaining({
        by: ['status'],
        where: {
          bill: { tenancy: { room: { house: { ownerId: OWNER_ID } } } },
        },
      }),
    );
  });

  it('an owner with no payments gets all-zero buckets', async () => {
    const svc = await buildService({
      user: { findFirst: jest.fn().mockResolvedValue(OWNER_ROW) },
      boardingHouse: { findMany: jest.fn().mockResolvedValue([]) },
      paymentSubmission: { groupBy: jest.fn().mockResolvedValue([]) },
    });

    const res = await svc.getOwnerDetail(OWNER_ID);

    const zero = { count: 0, total: '0.00' };
    expect(res.paymentsSummary).toEqual({
      pending: zero,
      accepted: zero,
      rejected: zero,
      total: zero,
    });
  });

  it('404s for a non-owner id', async () => {
    const svc = await buildService({
      user: { findFirst: jest.fn().mockResolvedValue(null) },
    });
    await expect(svc.getOwnerDetail('nope')).rejects.toThrow(
      NotFoundException,
    );
  });
});

describe('AdminService.getTenancySoa', () => {
  it('delegates to StatementsService with an ADMIN viewer', async () => {
    const buildStatement = jest.fn().mockResolvedValue({ ok: true });
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        AdminService,
        {
          provide: PrismaService,
          useValue: { auditLog: { create: jest.fn() } },
        },
        { provide: StatementsService, useValue: { buildStatement } },
        {
          provide: SubscriptionService,
          useValue: { autoLockOverCap: jest.fn() },
        },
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

describe('AdminService.listAdmins', () => {
  it('lists ADMIN-role accounts oldest-first and flags the caller row with isSelf', async () => {
    const rows = [
      {
        id: ACTOR_ID,
        name: 'Me',
        email: 'me@example.com',
        active: true,
        mustChangePassword: false,
        createdAt: new Date('2026-01-01T00:00:00.000Z'),
      },
      {
        id: ADMIN_ID,
        name: 'Other',
        email: 'other@example.com',
        active: true,
        mustChangePassword: true,
        createdAt: new Date('2026-02-01T00:00:00.000Z'),
      },
    ];
    const findMany = jest.fn().mockResolvedValue(rows);
    const svc = await buildService({ user: { findMany } });

    const res = await svc.listAdmins(ACTOR_ID);

    expect(findMany).toHaveBeenCalledWith({
      where: { role: Role.ADMIN },
      orderBy: { createdAt: 'asc' },
      select: expect.any(Object),
    });
    expect(res).toEqual([
      { ...rows[0], isSelf: true },
      { ...rows[1], isSelf: false },
    ]);
  });
});

describe('AdminService.createAdmin', () => {
  it('409s when the email is already registered', async () => {
    const findUnique = jest.fn().mockResolvedValue({ id: 'someone' });
    const create = jest.fn();
    const svc = await buildService({ user: { findUnique, create } });

    await expect(
      svc.createAdmin({ name: 'Jane', email: 'Taken@Example.com' }, ACTOR_ID),
    ).rejects.toThrow(ConflictException);
    // Lookup is on the normalized (lower-cased) email.
    expect(findUnique).toHaveBeenCalledWith({
      where: { email: 'taken@example.com' },
    });
    expect(create).not.toHaveBeenCalled();
  });

  it('creates the admin, returns the one-time password and records a CREATE_ADMIN audit', async () => {
    const findUnique = jest.fn().mockResolvedValue(null);
    const create = jest.fn().mockResolvedValue({
      id: ADMIN_ID,
      name: 'Jane',
      email: 'new@example.com',
      active: true,
      mustChangePassword: true,
      createdAt: new Date(),
    });
    const auditCreate = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      user: { findUnique, create },
      auditLog: { create: auditCreate },
    });

    const res = await svc.createAdmin(
      { name: 'Jane', email: 'New@Example.com' },
      ACTOR_ID,
    );

    expect(create.mock.calls[0][0].data).toMatchObject({
      role: Role.ADMIN,
      email: 'new@example.com',
      name: 'Jane',
      // Admin-issued temp password → the admin must rotate it on first login.
      mustChangePassword: true,
    });
    expect(typeof create.mock.calls[0][0].data.passwordHash).toBe('string');
    expect(res.admin).toMatchObject({ id: ADMIN_ID, isSelf: false });
    expect(typeof res.temporaryPassword).toBe('string');
    expect(res.temporaryPassword.length).toBeGreaterThan(0);
    expect(auditCreate.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'CREATE_ADMIN',
      targetType: 'User',
      targetId: ADMIN_ID,
      metadata: { email: 'new@example.com' },
    });
  });
});

describe('AdminService.setAdminActive', () => {
  it('rejects acting on your own account (409)', async () => {
    const update = jest.fn();
    const svc = await buildService({ user: { update } });

    await expect(
      svc.setAdminActive(ACTOR_ID, false, ACTOR_ID),
    ).rejects.toThrow(ConflictException);
    expect(update).not.toHaveBeenCalled();
  });

  it('404s when the target id does not resolve to any user', async () => {
    const findFirst = jest.fn().mockResolvedValue(null);
    const svc = await buildService({ user: { findFirst } });

    await expect(
      svc.setAdminActive(ADMIN_ID, false, ACTOR_ID),
    ).rejects.toThrow(NotFoundException);
  });

  it('409s when the target id belongs to a non-admin user', async () => {
    const findFirst = jest
      .fn()
      .mockResolvedValue({ id: ADMIN_ID, role: Role.OWNER });
    const svc = await buildService({ user: { findFirst } });

    await expect(
      svc.setAdminActive(ADMIN_ID, false, ACTOR_ID),
    ).rejects.toThrow(ConflictException);
  });

  it('deactivates the admin, kills sessions, and records a DEACTIVATE_ADMIN audit', async () => {
    const findFirst = jest
      .fn()
      .mockResolvedValue({ id: ADMIN_ID, role: Role.ADMIN });
    const update = jest.fn().mockResolvedValue({
      id: ADMIN_ID,
      name: 'Other',
      email: 'other@example.com',
      active: false,
      mustChangePassword: false,
      createdAt: new Date(),
    });
    const deleteMany = jest.fn().mockResolvedValue({});
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      user: { findFirst, update },
      refreshToken: { deleteMany },
      auditLog: { create },
    });

    const res = await svc.setAdminActive(ADMIN_ID, false, ACTOR_ID);

    expect(deleteMany).toHaveBeenCalledWith({ where: { userId: ADMIN_ID } });
    expect(create.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'DEACTIVATE_ADMIN',
      targetType: 'User',
      targetId: ADMIN_ID,
      metadata: { active: false },
    });
    expect(res).toMatchObject({ id: ADMIN_ID, isSelf: false });
  });
});

describe('AdminService.resetAdminPassword', () => {
  it('rejects resetting your own password (409)', async () => {
    const svc = await buildService({});

    await expect(svc.resetAdminPassword(ACTOR_ID, ACTOR_ID)).rejects.toThrow(
      ConflictException,
    );
  });

  it('re-rolls the password, kills sessions and records a RESET_ADMIN_PASSWORD audit', async () => {
    const findFirst = jest
      .fn()
      .mockResolvedValue({ id: ADMIN_ID, role: Role.ADMIN });
    const update = jest.fn().mockResolvedValue({});
    const deleteMany = jest.fn().mockResolvedValue({ count: 1 });
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService({
      user: { findFirst, update },
      refreshToken: { deleteMany },
      auditLog: { create },
    });

    const res = await svc.resetAdminPassword(ADMIN_ID, ACTOR_ID);

    const data = update.mock.calls[0][0].data;
    expect(typeof data.passwordHash).toBe('string');
    expect(data.mustChangePassword).toBe(true);
    expect(deleteMany).toHaveBeenCalledWith({ where: { userId: ADMIN_ID } });
    expect(create.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'RESET_ADMIN_PASSWORD',
      targetType: 'User',
      targetId: ADMIN_ID,
    });
    expect(res.adminId).toBe(ADMIN_ID);
    expect(typeof res.temporaryPassword).toBe('string');
    expect(res.temporaryPassword.length).toBeGreaterThan(0);
  });
});

describe('AdminService.listOwnerOrders', () => {
  const D = (v: number) => new Prisma.Decimal(v);
  const FAR_FUTURE = new Date('2099-01-01T00:00:00.000Z');

  it('404s when the id is not an owner', async () => {
    const svc = await buildService({
      user: { findFirst: jest.fn().mockResolvedValue(null) },
    });

    await expect(svc.listOwnerOrders(OWNER_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('derives bill status (VOIDED override), gates refundDue to REFUNDED orders, and folds status counts', async () => {
    const tenancy = {
      tenantName: 'Juan',
      graceDays: 0,
      room: { name: 'Room 1', house: { name: 'House A' } },
    };
    const rows = [
      {
        id: 'o1',
        createdAt: new Date('2026-03-03T00:00:00.000Z'),
        status: OrderStatus.CONFIRMED,
        requestedSlot: null,
        tenancy,
        lines: [
          {
            nameSnapshot: 'Meal',
            quantity: 2,
            unitPriceSnapshot: D(50),
            lineTotal: D(100),
          },
        ],
        // No accepted payments yet → UNPAID (not overdue: due date is far out).
        bill: {
          id: 'bill1',
          amount: D(100),
          dueDate: FAR_FUTURE,
          voidedAt: null,
          payments: [],
        },
      },
      {
        id: 'o2',
        createdAt: new Date('2026-03-02T00:00:00.000Z'),
        status: OrderStatus.REFUNDED,
        requestedSlot: null,
        tenancy,
        lines: [
          {
            nameSnapshot: 'Meal',
            quantity: 1,
            unitPriceSnapshot: D(200),
            lineTotal: D(200),
          },
        ],
        // Voided bill: status must read VOIDED regardless of payment totals.
        bill: {
          id: 'bill2',
          amount: D(200),
          dueDate: FAR_FUTURE,
          voidedAt: new Date('2026-02-01T00:00:00.000Z'),
          payments: [
            { amount: D(150), status: PaymentStatus.ACCEPTED },
            { amount: D(50), status: PaymentStatus.ACCEPTED },
          ],
        },
      },
      {
        id: 'o3',
        createdAt: new Date('2026-03-01T00:00:00.000Z'),
        status: OrderStatus.PENDING,
        requestedSlot: null,
        tenancy,
        lines: [
          {
            nameSnapshot: 'Meal',
            quantity: 1,
            unitPriceSnapshot: D(100),
            lineTotal: D(100),
          },
        ],
        // Fully paid, not voided → PAID.
        bill: {
          id: 'bill3',
          amount: D(100),
          dueDate: FAR_FUTURE,
          voidedAt: null,
          payments: [{ amount: D(100), status: PaymentStatus.ACCEPTED }],
        },
      },
    ];
    const groups = [
      { status: OrderStatus.CONFIRMED, _count: { _all: 1 } },
      { status: OrderStatus.REFUNDED, _count: { _all: 1 } },
      { status: OrderStatus.PENDING, _count: { _all: 1 } },
    ];
    const findFirst = jest
      .fn()
      .mockResolvedValue({ id: OWNER_ID, tier: Tier.PRO });
    const findMany = jest.fn().mockResolvedValue(rows);
    const groupBy = jest.fn().mockResolvedValue(groups);
    const svc = await buildService({
      user: { findFirst },
      order: { findMany, groupBy },
    });

    const res = await svc.listOwnerOrders(OWNER_ID);

    expect(findMany.mock.calls[0][0].where).toEqual({
      tenancy: { room: { house: { ownerId: OWNER_ID } } },
    });
    expect(res.items[0]).toMatchObject({
      id: 'o1',
      total: '100.00',
      bill: { id: 'bill1', status: 'UNPAID' },
      refundDue: null,
    });
    expect(res.items[1]).toMatchObject({
      id: 'o2',
      total: '200.00',
      bill: { id: 'bill2', status: 'VOIDED' },
      refundDue: '200.00',
    });
    expect(res.items[2]).toMatchObject({
      id: 'o3',
      total: '100.00',
      bill: { id: 'bill3', status: 'PAID' },
      refundDue: null,
    });
    expect(res.nextCursor).toBeNull();
    expect(res.counts).toEqual({
      PENDING: 1,
      CONFIRMED: 1,
      FULFILLED: 0,
      DECLINED: 0,
      CANCELLED: 0,
      REFUNDED: 1,
      total: 3,
    });
  });
});

describe('AdminService.lockOverCap', () => {
  it('404s when the id is not an owner', async () => {
    const svc = await buildService({
      user: { findFirst: jest.fn().mockResolvedValue(null) },
    });

    await expect(svc.lockOverCap(OWNER_ID, ACTOR_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('delegates to SubscriptionService.autoLockOverCap and records a LOCK_OVER_CAP audit with the summary', async () => {
    const findFirst = jest
      .fn()
      .mockResolvedValue({ id: OWNER_ID, tier: Tier.STANDARD });
    const summary = { lockedHouses: 1, lockedRooms: 2 };
    const autoLockOverCap = jest.fn().mockResolvedValue(summary);
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService(
      { user: { findFirst }, auditLog: { create } },
      { autoLockOverCap },
    );

    const res = await svc.lockOverCap(OWNER_ID, ACTOR_ID);

    expect(autoLockOverCap).toHaveBeenCalledWith(OWNER_ID);
    expect(create.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'LOCK_OVER_CAP',
      targetType: 'User',
      targetId: OWNER_ID,
      metadata: summary,
    });
    expect(res).toEqual(summary);
  });
});

describe('AdminService.getOwnerLocks', () => {
  it('404s when the id is not an owner', async () => {
    const svc = await buildService({
      user: { findFirst: jest.fn().mockResolvedValue(null) },
    });

    await expect(svc.getOwnerLocks(OWNER_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('builds house/room lock+occupancy rows and flags over-cap from tier caps', async () => {
    // FREE tier: houseCap 1, roomCap 5 (see tier-config.ts). Two unlocked
    // houses trips overCapHouses even though neither house's own room count
    // is over its (much higher) roomCap.
    const findFirst = jest
      .fn()
      .mockResolvedValue({ id: OWNER_ID, tier: Tier.FREE });
    const findMany = jest.fn().mockResolvedValue([
      {
        id: 'h1',
        name: 'House A',
        lockedAt: null,
        _count: { rooms: 2 },
        rooms: [
          {
            id: 'r1',
            name: 'Room 1',
            lockedAt: null,
            _count: { tenancies: 1 },
          },
          {
            id: 'r2',
            name: 'Room 2',
            lockedAt: new Date('2026-01-01T00:00:00.000Z'),
            _count: { tenancies: 0 },
          },
        ],
      },
      {
        id: 'h2',
        name: 'House B',
        lockedAt: null,
        _count: { rooms: 0 },
        rooms: [],
      },
    ]);
    const svc = await buildService({
      user: { findFirst },
      boardingHouse: { findMany },
    });

    const res = await svc.getOwnerLocks(OWNER_ID);

    expect(res.tier).toBe(Tier.FREE);
    expect(res.caps).toEqual({ houseCap: 1, roomCap: 5 });
    expect(res.usage).toEqual({ activeHouses: 2, totalHouses: 2 });
    expect(res.overCapHouses).toBe(true);
    expect(res.overCap).toBe(true);
    expect(res.houses).toEqual([
      {
        id: 'h1',
        name: 'House A',
        locked: false,
        roomCount: 2,
        activeRoomCount: 1,
        occupied: true,
        overCapRooms: false,
      },
      {
        id: 'h2',
        name: 'House B',
        locked: false,
        roomCount: 0,
        activeRoomCount: 0,
        occupied: false,
        overCapRooms: false,
      },
    ]);
    expect(res.rooms).toEqual([
      { id: 'r1', name: 'Room 1', houseId: 'h1', locked: false, occupied: true },
      { id: 'r2', name: 'Room 2', houseId: 'h1', locked: true, occupied: false },
    ]);
  });
});

describe('AdminService.lockHouse', () => {
  it('delegates to SubscriptionService.adminLockHouse and records a LOCK_HOUSE audit', async () => {
    const house = {
      id: 'house-1',
      name: 'House A',
      ownerId: OWNER_ID,
      lockedAt: new Date(),
    };
    const adminLockHouse = jest.fn().mockResolvedValue(house);
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService(
      { auditLog: { create } },
      { adminLockHouse },
    );

    const res = await svc.lockHouse('house-1', ACTOR_ID);

    expect(adminLockHouse).toHaveBeenCalledWith('house-1');
    expect(create.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'LOCK_HOUSE',
      targetType: 'BoardingHouse',
      targetId: 'house-1',
      metadata: { ownerId: OWNER_ID },
    });
    expect(res).toEqual(house);
  });
});

describe('AdminService.unlockHouse', () => {
  it('delegates to SubscriptionService.adminUnlockHouse and records an UNLOCK_HOUSE audit', async () => {
    const house = {
      id: 'house-1',
      name: 'House A',
      ownerId: OWNER_ID,
      lockedAt: null,
    };
    const adminUnlockHouse = jest.fn().mockResolvedValue(house);
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService(
      { auditLog: { create } },
      { adminUnlockHouse },
    );

    const res = await svc.unlockHouse('house-1', ACTOR_ID);

    expect(adminUnlockHouse).toHaveBeenCalledWith('house-1');
    expect(create.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'UNLOCK_HOUSE',
      targetType: 'BoardingHouse',
      targetId: 'house-1',
      metadata: { ownerId: OWNER_ID },
    });
    expect(res).toEqual(house);
  });
});

describe('AdminService.lockRoom', () => {
  it('delegates to SubscriptionService.adminLockRoom and records a LOCK_ROOM audit', async () => {
    const room = {
      id: 'room-1',
      name: 'Room 1',
      houseId: 'house-1',
      lockedAt: new Date(),
      ownerId: OWNER_ID,
    };
    const adminLockRoom = jest.fn().mockResolvedValue(room);
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService({ auditLog: { create } }, { adminLockRoom });

    const res = await svc.lockRoom('room-1', ACTOR_ID);

    expect(adminLockRoom).toHaveBeenCalledWith('room-1');
    expect(create.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'LOCK_ROOM',
      targetType: 'Room',
      targetId: 'room-1',
      metadata: { ownerId: OWNER_ID, houseId: 'house-1' },
    });
    expect(res).toEqual(room);
  });
});

describe('AdminService.unlockRoom', () => {
  it('delegates to SubscriptionService.adminUnlockRoom and records an UNLOCK_ROOM audit', async () => {
    const room = {
      id: 'room-1',
      name: 'Room 1',
      houseId: 'house-1',
      lockedAt: null,
      ownerId: OWNER_ID,
    };
    const adminUnlockRoom = jest.fn().mockResolvedValue(room);
    const create = jest.fn().mockResolvedValue({});
    const svc = await buildService(
      { auditLog: { create } },
      { adminUnlockRoom },
    );

    const res = await svc.unlockRoom('room-1', ACTOR_ID);

    expect(adminUnlockRoom).toHaveBeenCalledWith('room-1');
    expect(create.mock.calls[0][0].data).toMatchObject({
      actorId: ACTOR_ID,
      action: 'UNLOCK_ROOM',
      targetType: 'Room',
      targetId: 'room-1',
      metadata: { ownerId: OWNER_ID, houseId: 'house-1' },
    });
    expect(res).toEqual(room);
  });
});
