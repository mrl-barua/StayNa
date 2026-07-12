import {
  BadRequestException,
  ConflictException,
  NotFoundException,
} from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { OwnerAuditAction } from '../common/audit';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { HouseRulesService } from './house-rules.service';

const OWNER_ID = 'owner-uuid';
const HOUSE_ID = 'house-uuid';
const RULE_ID = 'rule-uuid';
const USER_ID = 'user-uuid';

function makePrisma(overrides: Record<string, unknown> = {}) {
  const tx = {
    houseRule: {
      aggregate: jest.fn().mockResolvedValue({ _max: { sortOrder: null } }),
      create: jest.fn().mockResolvedValue({ id: RULE_ID }),
      update: jest.fn().mockResolvedValue({ id: RULE_ID }),
      delete: jest.fn().mockResolvedValue({ id: RULE_ID }),
      findMany: jest.fn().mockResolvedValue([]),
    },
    auditLog: { create: jest.fn().mockResolvedValue({}) },
  };
  const prisma = {
    $transaction: jest.fn(
      (cb: (txc: typeof tx) => Promise<unknown>): Promise<unknown> => cb(tx),
    ),
    boardingHouse: {
      findFirst: jest
        .fn()
        .mockResolvedValue({ id: HOUSE_ID, archivedAt: null }),
    },
    houseRule: {
      findMany: jest.fn().mockResolvedValue([]),
      findFirst: jest.fn(),
    },
    tenancy: { findFirst: jest.fn() },
    houseRuleAcknowledgement: { upsert: jest.fn() },
    ...overrides,
  };
  return { prisma, tx };
}

async function buildService(
  prisma: object,
  notifications: object = { create: jest.fn().mockResolvedValue({}) },
): Promise<HouseRulesService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      HouseRulesService,
      { provide: PrismaService, useValue: prisma },
      { provide: NotificationsService, useValue: notifications },
    ],
  }).compile();
  return module.get(HouseRulesService);
}

describe('HouseRulesService.listForHouse()', () => {
  it("scopes to the owner's house, ordered by sortOrder then createdAt", async () => {
    const { prisma } = makePrisma();
    const svc = await buildService(prisma);

    await svc.listForHouse(OWNER_ID, HOUSE_ID);

    expect(prisma.boardingHouse.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({ where: { id: HOUSE_ID, ownerId: OWNER_ID } }),
    );
    expect(prisma.houseRule.findMany).toHaveBeenCalledWith({
      where: { houseId: HOUSE_ID },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    });
  });

  it("someone else's house -> NotFound (IDOR)", async () => {
    const { prisma } = makePrisma({
      boardingHouse: { findFirst: jest.fn().mockResolvedValue(null) },
    });
    const svc = await buildService(prisma);

    await expect(svc.listForHouse(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      NotFoundException,
    );
  });
});

describe('HouseRulesService.create()', () => {
  it('appends at the end of the current order and writes a CREATE_HOUSE_RULE audit row', async () => {
    const { prisma, tx } = makePrisma();
    (tx.houseRule.aggregate as jest.Mock).mockResolvedValue({
      _max: { sortOrder: 2 },
    });
    const svc = await buildService(prisma);

    await svc.create(OWNER_ID, HOUSE_ID, { title: 'Curfew', body: '10pm' });

    const createArg = tx.houseRule.create.mock.calls[0][0] as {
      data: Record<string, unknown>;
    };
    expect(createArg.data.sortOrder).toBe(3);
    expect(createArg.data.houseId).toBe(HOUSE_ID);
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { action: string };
    };
    expect(auditArg.data.action).toBe(OwnerAuditAction.CREATE_HOUSE_RULE);
  });

  it('first rule in a house starts sortOrder at 0', async () => {
    const { prisma, tx } = makePrisma();
    const svc = await buildService(prisma);

    await svc.create(OWNER_ID, HOUSE_ID, { title: 'No pets', body: 'None' });

    const createArg = tx.houseRule.create.mock.calls[0][0] as {
      data: { sortOrder: number };
    };
    expect(createArg.data.sortOrder).toBe(0);
  });

  it('archived house -> 409, nothing written', async () => {
    const { prisma, tx } = makePrisma({
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, archivedAt: new Date() }),
      },
    });
    const svc = await buildService(prisma);

    await expect(
      svc.create(OWNER_ID, HOUSE_ID, { title: 'x', body: 'y' }),
    ).rejects.toThrow(ConflictException);
    expect(tx.houseRule.create).not.toHaveBeenCalled();
  });
});

describe('HouseRulesService.update()', () => {
  it("someone else's house -> NotFound", async () => {
    const { prisma, tx } = makePrisma({
      boardingHouse: { findFirst: jest.fn().mockResolvedValue(null) },
    });
    const svc = await buildService(prisma);

    await expect(
      svc.update(OWNER_ID, HOUSE_ID, RULE_ID, { title: 'x' }),
    ).rejects.toThrow(NotFoundException);
    expect(tx.houseRule.update).not.toHaveBeenCalled();
  });

  it('archived house -> 409 (read-only)', async () => {
    const { prisma, tx } = makePrisma({
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, archivedAt: new Date() }),
      },
    });
    const svc = await buildService(prisma);

    await expect(
      svc.update(OWNER_ID, HOUSE_ID, RULE_ID, { title: 'x' }),
    ).rejects.toThrow(ConflictException);
    expect(tx.houseRule.update).not.toHaveBeenCalled();
  });

  it("a rule from another house -> NotFound (cross-house IDOR)", async () => {
    const { prisma, tx } = makePrisma();
    (prisma.houseRule.findFirst as jest.Mock).mockResolvedValue(null);
    const svc = await buildService(prisma);

    await expect(
      svc.update(OWNER_ID, HOUSE_ID, RULE_ID, { title: 'x' }),
    ).rejects.toThrow(NotFoundException);
    expect(tx.houseRule.update).not.toHaveBeenCalled();
  });

  it('updates the rule and writes an UPDATE_HOUSE_RULE audit row', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.houseRule.findFirst as jest.Mock).mockResolvedValue({
      id: RULE_ID,
    });
    const svc = await buildService(prisma);

    await svc.update(OWNER_ID, HOUSE_ID, RULE_ID, {
      title: 'Quiet hours',
      body: '10pm-6am',
    });

    expect(tx.houseRule.update).toHaveBeenCalledWith({
      where: { id: RULE_ID },
      data: { title: 'Quiet hours', body: '10pm-6am' },
    });
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { action: string };
    };
    expect(auditArg.data.action).toBe(OwnerAuditAction.UPDATE_HOUSE_RULE);
  });
});

describe('HouseRulesService.remove()', () => {
  it('archived house -> 409, nothing deleted', async () => {
    const { prisma, tx } = makePrisma({
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, archivedAt: new Date() }),
      },
    });
    const svc = await buildService(prisma);

    await expect(svc.remove(OWNER_ID, HOUSE_ID, RULE_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(tx.houseRule.delete).not.toHaveBeenCalled();
  });

  it('deletes the rule and writes a DELETE_HOUSE_RULE audit row with its title', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.houseRule.findFirst as jest.Mock).mockResolvedValue({
      id: RULE_ID,
      title: 'Curfew',
    });
    const svc = await buildService(prisma);

    const result = await svc.remove(OWNER_ID, HOUSE_ID, RULE_ID);

    expect(result).toEqual({ deleted: true });
    expect(tx.houseRule.delete).toHaveBeenCalledWith({
      where: { id: RULE_ID },
    });
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { metadata: { title: string } };
    };
    expect(auditArg.data.metadata.title).toBe('Curfew');
  });
});

describe('HouseRulesService.reorder()', () => {
  it('rejects a partial list (missing an existing rule id)', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.houseRule.findMany as jest.Mock).mockResolvedValue([
      { id: 'r1' },
      { id: 'r2' },
    ]);
    const svc = await buildService(prisma);

    await expect(
      svc.reorder(OWNER_ID, HOUSE_ID, ['r1']),
    ).rejects.toThrow(BadRequestException);
    expect(tx.houseRule.update).not.toHaveBeenCalled();
  });

  it('rejects a duplicate id in the incoming list', async () => {
    const { prisma } = makePrisma();
    (prisma.houseRule.findMany as jest.Mock).mockResolvedValue([
      { id: 'r1' },
      { id: 'r2' },
    ]);
    const svc = await buildService(prisma);

    await expect(
      svc.reorder(OWNER_ID, HOUSE_ID, ['r1', 'r1']),
    ).rejects.toThrow(BadRequestException);
  });

  it('rejects an id foreign to this house', async () => {
    const { prisma } = makePrisma();
    (prisma.houseRule.findMany as jest.Mock).mockResolvedValue([
      { id: 'r1' },
      { id: 'r2' },
    ]);
    const svc = await buildService(prisma);

    await expect(
      svc.reorder(OWNER_ID, HOUSE_ID, ['r1', 'foreign']),
    ).rejects.toThrow(BadRequestException);
  });

  it('a valid permutation rewrites sortOrder by array index and audits it', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.houseRule.findMany as jest.Mock).mockResolvedValue([
      { id: 'r1' },
      { id: 'r2' },
    ]);
    const svc = await buildService(prisma);

    await svc.reorder(OWNER_ID, HOUSE_ID, ['r2', 'r1']);

    expect(tx.houseRule.update).toHaveBeenNthCalledWith(1, {
      where: { id: 'r2' },
      data: { sortOrder: 0 },
    });
    expect(tx.houseRule.update).toHaveBeenNthCalledWith(2, {
      where: { id: 'r1' },
      data: { sortOrder: 1 },
    });
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { action: string };
    };
    expect(auditArg.data.action).toBe(OwnerAuditAction.REORDER_HOUSE_RULES);
  });

  it('archived house -> 409, nothing reordered', async () => {
    const { prisma, tx } = makePrisma({
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, archivedAt: new Date() }),
      },
    });
    const svc = await buildService(prisma);

    await expect(
      svc.reorder(OWNER_ID, HOUSE_ID, []),
    ).rejects.toThrow(ConflictException);
    expect(tx.houseRule.update).not.toHaveBeenCalled();
  });
});

describe('HouseRulesService.rulesForMe()', () => {
  it('no active tenancy -> empty rules, null acknowledgedAt (graceful degrade)', async () => {
    const { prisma } = makePrisma();
    (prisma.tenancy.findFirst as jest.Mock).mockResolvedValue(null);
    const svc = await buildService(prisma);

    const result = await svc.rulesForMe(USER_ID);

    expect(result).toEqual({ rules: [], acknowledgedAt: null });
  });

  it("returns the tenant's house rules plus acknowledgement state", async () => {
    const { prisma } = makePrisma();
    (prisma.tenancy.findFirst as jest.Mock).mockResolvedValue({
      room: { houseId: HOUSE_ID },
      rulesAcknowledgement: { acknowledgedAt: new Date('2026-01-01') },
    });
    (prisma.houseRule.findMany as jest.Mock).mockResolvedValue([
      { id: RULE_ID, title: 'Curfew' },
    ]);
    const svc = await buildService(prisma);

    const result = await svc.rulesForMe(USER_ID);

    expect(prisma.houseRule.findMany).toHaveBeenCalledWith(
      expect.objectContaining({ where: { houseId: HOUSE_ID } }),
    );
    expect(result.rules).toHaveLength(1);
    expect(result.acknowledgedAt).toEqual(new Date('2026-01-01'));
  });

  it('not yet acknowledged -> acknowledgedAt is null', async () => {
    const { prisma } = makePrisma();
    (prisma.tenancy.findFirst as jest.Mock).mockResolvedValue({
      room: { houseId: HOUSE_ID },
      rulesAcknowledgement: null,
    });
    const svc = await buildService(prisma);

    const result = await svc.rulesForMe(USER_ID);

    expect(result.acknowledgedAt).toBeNull();
  });
});

describe('HouseRulesService.acknowledge()', () => {
  it('no active tenancy -> NotFound', async () => {
    const { prisma } = makePrisma();
    (prisma.tenancy.findFirst as jest.Mock).mockResolvedValue(null);
    const svc = await buildService(prisma);

    await expect(svc.acknowledge(USER_ID)).rejects.toThrow(NotFoundException);
  });

  it('already acknowledged -> idempotent, returns the original timestamp without notifying again', async () => {
    const { prisma } = makePrisma();
    const notifications = { create: jest.fn() };
    const already = new Date('2026-01-01');
    (prisma.tenancy.findFirst as jest.Mock).mockResolvedValue({
      id: 'tenancy-1',
      tenantName: 'Juan',
      rulesAcknowledgement: { acknowledgedAt: already },
      room: { house: { ownerId: OWNER_ID, name: 'Sunrise' } },
    });
    const svc = await buildService(prisma, notifications);

    const result = await svc.acknowledge(USER_ID);

    expect(result).toEqual({ acknowledgedAt: already });
    expect(prisma.houseRuleAcknowledgement.upsert).not.toHaveBeenCalled();
    expect(notifications.create).not.toHaveBeenCalled();
  });

  it('first acknowledgement creates the row and notifies the owner once', async () => {
    const { prisma } = makePrisma();
    const notifications = { create: jest.fn().mockResolvedValue({}) };
    const now = new Date('2026-07-01');
    (prisma.tenancy.findFirst as jest.Mock).mockResolvedValue({
      id: 'tenancy-1',
      tenantName: 'Juan',
      rulesAcknowledgement: null,
      room: { house: { ownerId: OWNER_ID, name: 'Sunrise' } },
    });
    (prisma.houseRuleAcknowledgement.upsert as jest.Mock).mockResolvedValue({
      acknowledgedAt: now,
    });
    const svc = await buildService(prisma, notifications);

    const result = await svc.acknowledge(USER_ID);

    expect(result).toEqual({ acknowledgedAt: now });
    expect(prisma.houseRuleAcknowledgement.upsert).toHaveBeenCalledWith({
      where: { tenancyId: 'tenancy-1' },
      create: { tenancyId: 'tenancy-1' },
      update: {},
    });
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: OWNER_ID,
        type: NotificationType.HOUSE_RULES_ACKNOWLEDGED,
      }),
    );
  });
});
