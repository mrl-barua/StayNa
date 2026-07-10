import { ConflictException, NotFoundException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Prisma, TenancyStatus } from '@prisma/client';
import { validate } from 'class-validator';
import { OwnerAuditAction } from '../common/audit';
import { PrismaService } from '../prisma/prisma.service';
import { BillTemplatesService } from './bill-templates.service';
import { CreateBillTemplateDto } from './dto/bill-templates.dto';

const OWNER_ID = 'owner-uuid';
const HOUSE_ID = 'house-uuid';
const TEMPLATE_ID = 'template-uuid';
const TENANCY_ID = 'tenancy-uuid';

const CREATE_DTO = {
  description: 'Electricity',
  amount: 450,
  dueDay: 5,
};

/** Prisma mock whose $transaction hands the callback a tx with the given delegates. */
function makePrisma(overrides: Record<string, unknown> = {}) {
  const tx = {
    billTemplate: {
      create: jest.fn().mockResolvedValue({ id: TEMPLATE_ID }),
      update: jest.fn().mockResolvedValue({ id: TEMPLATE_ID, active: false }),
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
    billTemplate: {
      findFirst: jest.fn(),
      findMany: jest.fn().mockResolvedValue([]),
    },
    tenancy: { findFirst: jest.fn() },
    ...overrides,
  };
  return { prisma, tx };
}

async function buildService(prisma: object): Promise<BillTemplatesService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      BillTemplatesService,
      { provide: PrismaService, useValue: prisma },
    ],
  }).compile();
  return module.get(BillTemplatesService);
}

describe('BillTemplatesService.create()', () => {
  it('creates the template and its audit row in the same transaction', async () => {
    const { prisma, tx } = makePrisma();
    const svc = await buildService(prisma);

    await svc.create(OWNER_ID, HOUSE_ID, CREATE_DTO);

    // IDOR gate: the house lookup is scoped to the caller.
    expect(prisma.boardingHouse.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: HOUSE_ID, ownerId: OWNER_ID },
      }),
    );
    const createArg = tx.billTemplate.create.mock.calls[0][0] as {
      data: Record<string, unknown>;
    };
    expect(createArg.data.houseId).toBe(HOUSE_ID);
    expect(createArg.data.tenancyId).toBeNull();
    expect(createArg.data.dueDay).toBe(5);
    expect(
      (createArg.data.amount as Prisma.Decimal).equals(new Prisma.Decimal(450)),
    ).toBe(true);
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { action: string; targetType: string };
    };
    expect(auditArg.data.action).toBe(OwnerAuditAction.CREATE_BILL_TEMPLATE);
    expect(auditArg.data.targetType).toBe('BillTemplate');
  });

  it("someone else's house → NotFound, nothing written (IDOR)", async () => {
    const { prisma, tx } = makePrisma({
      boardingHouse: { findFirst: jest.fn().mockResolvedValue(null) },
    });
    const svc = await buildService(prisma);

    await expect(svc.create(OWNER_ID, HOUSE_ID, CREATE_DTO)).rejects.toThrow(
      NotFoundException,
    );
    expect(tx.billTemplate.create).not.toHaveBeenCalled();
  });

  it('archived house → 409, nothing written', async () => {
    const { prisma, tx } = makePrisma({
      boardingHouse: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: HOUSE_ID, archivedAt: new Date() }),
      },
    });
    const svc = await buildService(prisma);

    await expect(svc.create(OWNER_ID, HOUSE_ID, CREATE_DTO)).rejects.toThrow(
      ConflictException,
    );
    expect(tx.billTemplate.create).not.toHaveBeenCalled();
  });

  it('tenancy-scoped: the tenancy must live in THIS house and not be archived', async () => {
    const { prisma, tx } = makePrisma();
    const findTenancy = prisma.tenancy.findFirst as jest.Mock;
    findTenancy.mockResolvedValue({ id: TENANCY_ID });
    const svc = await buildService(prisma);

    await svc.create(OWNER_ID, HOUSE_ID, {
      ...CREATE_DTO,
      tenancyId: TENANCY_ID,
    });

    expect(findTenancy).toHaveBeenCalledWith(
      expect.objectContaining({
        where: {
          id: TENANCY_ID,
          room: { houseId: HOUSE_ID },
          status: { not: TenancyStatus.ARCHIVED },
        },
      }),
    );
    const createArg = tx.billTemplate.create.mock.calls[0][0] as {
      data: { tenancyId: string };
    };
    expect(createArg.data.tenancyId).toBe(TENANCY_ID);
  });

  it("a tenancy from another house → NotFound, nothing written (cross-house IDOR)", async () => {
    const { prisma, tx } = makePrisma();
    (prisma.tenancy.findFirst as jest.Mock).mockResolvedValue(null);
    const svc = await buildService(prisma);

    await expect(
      svc.create(OWNER_ID, HOUSE_ID, { ...CREATE_DTO, tenancyId: TENANCY_ID }),
    ).rejects.toThrow(NotFoundException);
    expect(tx.billTemplate.create).not.toHaveBeenCalled();
  });
});

describe('BillTemplatesService.listForHouse()', () => {
  it("scopes to the owner's house and returns inactive templates too", async () => {
    const { prisma } = makePrisma();
    const svc = await buildService(prisma);

    await svc.listForHouse(OWNER_ID, HOUSE_ID);

    expect(prisma.boardingHouse.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({ where: { id: HOUSE_ID, ownerId: OWNER_ID } }),
    );
    const arg = (prisma.billTemplate.findMany as jest.Mock).mock
      .calls[0][0] as { where: Record<string, unknown> };
    // No `active` filter: the owner manages paused templates from the same list.
    expect(arg.where).toEqual({ houseId: HOUSE_ID });
  });
});

describe('BillTemplatesService.update()', () => {
  it("someone else's template → NotFound (IDOR via house.ownerId)", async () => {
    const { prisma, tx } = makePrisma();
    (prisma.billTemplate.findFirst as jest.Mock).mockResolvedValue(null);
    const svc = await buildService(prisma);

    await expect(
      svc.update(OWNER_ID, TEMPLATE_ID, { amount: 500 }),
    ).rejects.toThrow(NotFoundException);
    expect(prisma.billTemplate.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: TEMPLATE_ID, house: { ownerId: OWNER_ID } },
      }),
    );
    expect(tx.billTemplate.update).not.toHaveBeenCalled();
  });

  it('updates fields and writes an UPDATE_BILL_TEMPLATE audit row atomically', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.billTemplate.findFirst as jest.Mock).mockResolvedValue({
      id: TEMPLATE_ID,
      active: true,
    });
    const svc = await buildService(prisma);

    await svc.update(OWNER_ID, TEMPLATE_ID, { amount: 500, dueDay: 10 });

    const updateArg = tx.billTemplate.update.mock.calls[0][0] as {
      data: Record<string, unknown>;
    };
    expect(
      (updateArg.data.amount as Prisma.Decimal).equals(new Prisma.Decimal(500)),
    ).toBe(true);
    expect(updateArg.data.dueDay).toBe(10);
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { action: string; targetId: string };
    };
    expect(auditArg.data.action).toBe(OwnerAuditAction.UPDATE_BILL_TEMPLATE);
    expect(auditArg.data.targetId).toBe(TEMPLATE_ID);
  });
});

describe('BillTemplatesService.deactivate()', () => {
  it('sets active=false with a DEACTIVATE_BILL_TEMPLATE audit row', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.billTemplate.findFirst as jest.Mock).mockResolvedValue({
      id: TEMPLATE_ID,
      active: true,
    });
    const svc = await buildService(prisma);

    await svc.deactivate(OWNER_ID, TEMPLATE_ID);

    const updateArg = tx.billTemplate.update.mock.calls[0][0] as {
      where: { id: string };
      data: { active: boolean };
    };
    expect(updateArg.where.id).toBe(TEMPLATE_ID);
    expect(updateArg.data.active).toBe(false);
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { action: string };
    };
    expect(auditArg.data.action).toBe(
      OwnerAuditAction.DEACTIVATE_BILL_TEMPLATE,
    );
  });

  it('already inactive → idempotent no-op (no write, no duplicate audit)', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.billTemplate.findFirst as jest.Mock).mockResolvedValue({
      id: TEMPLATE_ID,
      active: false,
    });
    const svc = await buildService(prisma);

    const result = await svc.deactivate(OWNER_ID, TEMPLATE_ID);

    expect(result).toEqual({ id: TEMPLATE_ID, active: false });
    expect(tx.billTemplate.update).not.toHaveBeenCalled();
    expect(tx.auditLog.create).not.toHaveBeenCalled();
  });
});

describe('CreateBillTemplateDto dueDay validation (1-28)', () => {
  async function dueDayErrors(dueDay: number) {
    const dto = Object.assign(new CreateBillTemplateDto(), {
      ...CREATE_DTO,
      dueDay,
    });
    const errors = await validate(dto);
    return errors.filter((e) => e.property === 'dueDay');
  }

  it('rejects 0 and 29 (a dueDay > 28 would skip short months)', async () => {
    expect(await dueDayErrors(0)).not.toHaveLength(0);
    expect(await dueDayErrors(29)).not.toHaveLength(0);
  });

  it('accepts the 1 and 28 boundaries', async () => {
    expect(await dueDayErrors(1)).toHaveLength(0);
    expect(await dueDayErrors(28)).toHaveLength(0);
  });

  it('rejects a non-integer dueDay', async () => {
    expect(await dueDayErrors(5.5)).not.toHaveLength(0);
  });
});
