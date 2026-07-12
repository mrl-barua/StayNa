import { ConflictException, NotFoundException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { ExpenseCategory, Prisma } from '@prisma/client';
import { OwnerAuditAction } from '../common/audit';
import { PrismaService } from '../prisma/prisma.service';
import { ExpensesService } from './expenses.service';

const OWNER_ID = 'owner-uuid';
const HOUSE_ID = 'house-uuid';
const EXPENSE_ID = 'expense-uuid';

const CREATE_DTO = {
  category: ExpenseCategory.UTILITIES,
  amount: 1500,
  incurredOn: '2026-07-01',
};

/** Prisma mock whose $transaction hands the callback a tx with the given delegates. */
function makePrisma(overrides: Record<string, unknown> = {}) {
  const tx = {
    expense: {
      create: jest.fn().mockResolvedValue({ id: EXPENSE_ID }),
      update: jest.fn().mockResolvedValue({ id: EXPENSE_ID }),
      delete: jest.fn().mockResolvedValue({ id: EXPENSE_ID }),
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
    expense: {
      findFirst: jest.fn(),
      findMany: jest.fn().mockResolvedValue([]),
    },
    ...overrides,
  };
  return { prisma, tx };
}

async function buildService(prisma: object): Promise<ExpensesService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [ExpensesService, { provide: PrismaService, useValue: prisma }],
  }).compile();
  return module.get(ExpensesService);
}

describe('ExpensesService.create()', () => {
  it('creates the expense and its audit row in the same transaction', async () => {
    const { prisma, tx } = makePrisma();
    const svc = await buildService(prisma);

    await svc.create(OWNER_ID, HOUSE_ID, CREATE_DTO);

    expect(prisma.boardingHouse.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({ where: { id: HOUSE_ID, ownerId: OWNER_ID } }),
    );
    const createArg = tx.expense.create.mock.calls[0][0] as {
      data: Record<string, unknown>;
    };
    expect(createArg.data.houseId).toBe(HOUSE_ID);
    expect(createArg.data.category).toBe(ExpenseCategory.UTILITIES);
    expect(
      (createArg.data.amount as Prisma.Decimal).equals(new Prisma.Decimal(1500)),
    ).toBe(true);
    expect(createArg.data.incurredOn).toEqual(new Date('2026-07-01'));
    expect(createArg.data.note).toBeNull();
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { action: string; targetType: string };
    };
    expect(auditArg.data.action).toBe(OwnerAuditAction.CREATE_EXPENSE);
    expect(auditArg.data.targetType).toBe('Expense');
  });

  it("someone else's house -> NotFound, nothing written (IDOR)", async () => {
    const { prisma, tx } = makePrisma({
      boardingHouse: { findFirst: jest.fn().mockResolvedValue(null) },
    });
    const svc = await buildService(prisma);

    await expect(svc.create(OWNER_ID, HOUSE_ID, CREATE_DTO)).rejects.toThrow(
      NotFoundException,
    );
    expect(tx.expense.create).not.toHaveBeenCalled();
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

    await expect(svc.create(OWNER_ID, HOUSE_ID, CREATE_DTO)).rejects.toThrow(
      ConflictException,
    );
    expect(tx.expense.create).not.toHaveBeenCalled();
  });
});

describe('ExpensesService.list()', () => {
  it("scopes to the owner's house with no extra filters by default", async () => {
    const { prisma } = makePrisma();
    const svc = await buildService(prisma);

    await svc.list(OWNER_ID, HOUSE_ID);

    expect(prisma.boardingHouse.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({ where: { id: HOUSE_ID, ownerId: OWNER_ID } }),
    );
    const arg = (prisma.expense.findMany as jest.Mock).mock.calls[0][0] as {
      where: Record<string, unknown>;
    };
    expect(arg.where).toEqual({ houseId: HOUSE_ID });
  });

  it('composes category and from/to date filters', async () => {
    const { prisma } = makePrisma();
    const svc = await buildService(prisma);

    await svc.list(OWNER_ID, HOUSE_ID, {
      category: ExpenseCategory.REPAIRS,
      from: '2026-06-01',
      to: '2026-06-30',
    });

    const arg = (prisma.expense.findMany as jest.Mock).mock.calls[0][0] as {
      where: {
        category: string;
        incurredOn: { gte: Date; lte: Date };
      };
    };
    expect(arg.where.category).toBe(ExpenseCategory.REPAIRS);
    expect(arg.where.incurredOn.gte).toEqual(new Date('2026-06-01'));
    expect(arg.where.incurredOn.lte).toEqual(new Date('2026-06-30'));
  });

  it("someone else's house -> NotFound (IDOR)", async () => {
    const { prisma } = makePrisma({
      boardingHouse: { findFirst: jest.fn().mockResolvedValue(null) },
    });
    const svc = await buildService(prisma);

    await expect(svc.list(OWNER_ID, HOUSE_ID)).rejects.toThrow(
      NotFoundException,
    );
  });
});

describe('ExpensesService.update()', () => {
  it("someone else's expense -> NotFound (IDOR via house.ownerId)", async () => {
    const { prisma, tx } = makePrisma();
    (prisma.expense.findFirst as jest.Mock).mockResolvedValue(null);
    const svc = await buildService(prisma);

    await expect(
      svc.update(OWNER_ID, EXPENSE_ID, { amount: 200 }),
    ).rejects.toThrow(NotFoundException);
    expect(prisma.expense.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: EXPENSE_ID, house: { ownerId: OWNER_ID } },
      }),
    );
    expect(tx.expense.update).not.toHaveBeenCalled();
  });

  it('archived house -> 409, nothing written', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.expense.findFirst as jest.Mock).mockResolvedValue({
      id: EXPENSE_ID,
      houseId: HOUSE_ID,
      category: ExpenseCategory.UTILITIES,
      amount: new Prisma.Decimal(500),
      house: { archivedAt: new Date() },
    });
    const svc = await buildService(prisma);

    await expect(
      svc.update(OWNER_ID, EXPENSE_ID, { amount: 200 }),
    ).rejects.toThrow(ConflictException);
    expect(tx.expense.update).not.toHaveBeenCalled();
  });

  it('updates fields and writes an UPDATE_EXPENSE audit row with before/after amounts', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.expense.findFirst as jest.Mock).mockResolvedValue({
      id: EXPENSE_ID,
      houseId: HOUSE_ID,
      category: ExpenseCategory.UTILITIES,
      amount: new Prisma.Decimal(500),
      house: { archivedAt: null },
    });
    const svc = await buildService(prisma);

    await svc.update(OWNER_ID, EXPENSE_ID, {
      amount: 750,
      category: ExpenseCategory.REPAIRS,
    });

    const updateArg = tx.expense.update.mock.calls[0][0] as {
      data: Record<string, unknown>;
    };
    expect(
      (updateArg.data.amount as Prisma.Decimal).equals(new Prisma.Decimal(750)),
    ).toBe(true);
    expect(updateArg.data.category).toBe(ExpenseCategory.REPAIRS);
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: {
        action: string;
        metadata: {
          categoryFrom: string;
          categoryTo: string;
          amountFrom: string;
          amountTo: string;
        };
      };
    };
    expect(auditArg.data.action).toBe(OwnerAuditAction.UPDATE_EXPENSE);
    expect(auditArg.data.metadata.categoryFrom).toBe(ExpenseCategory.UTILITIES);
    expect(auditArg.data.metadata.categoryTo).toBe(ExpenseCategory.REPAIRS);
    expect(auditArg.data.metadata.amountFrom).toBe('500.00');
    expect(auditArg.data.metadata.amountTo).toBe('750.00');
  });

  it('a partial update with no amount/category keeps the existing values in the audit metadata', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.expense.findFirst as jest.Mock).mockResolvedValue({
      id: EXPENSE_ID,
      houseId: HOUSE_ID,
      category: ExpenseCategory.UTILITIES,
      amount: new Prisma.Decimal(500),
      house: { archivedAt: null },
    });
    const svc = await buildService(prisma);

    await svc.update(OWNER_ID, EXPENSE_ID, { note: 'Paid late' });

    const updateArg = tx.expense.update.mock.calls[0][0] as {
      data: { amount: unknown; category: unknown; note: string };
    };
    expect(updateArg.data.amount).toBeUndefined();
    expect(updateArg.data.category).toBeUndefined();
    expect(updateArg.data.note).toBe('Paid late');
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { metadata: { categoryTo: string; amountTo: string } };
    };
    expect(auditArg.data.metadata.categoryTo).toBe(ExpenseCategory.UTILITIES);
    expect(auditArg.data.metadata.amountTo).toBe('500.00');
  });
});

describe('ExpensesService.remove()', () => {
  it("someone else's expense -> NotFound (IDOR)", async () => {
    const { prisma, tx } = makePrisma();
    (prisma.expense.findFirst as jest.Mock).mockResolvedValue(null);
    const svc = await buildService(prisma);

    await expect(svc.remove(OWNER_ID, EXPENSE_ID)).rejects.toThrow(
      NotFoundException,
    );
    expect(tx.expense.delete).not.toHaveBeenCalled();
  });

  it('archived house -> 409, nothing deleted', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.expense.findFirst as jest.Mock).mockResolvedValue({
      id: EXPENSE_ID,
      houseId: HOUSE_ID,
      category: ExpenseCategory.UTILITIES,
      amount: new Prisma.Decimal(500),
      house: { archivedAt: new Date() },
    });
    const svc = await buildService(prisma);

    await expect(svc.remove(OWNER_ID, EXPENSE_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(tx.expense.delete).not.toHaveBeenCalled();
  });

  it('deletes the expense and writes a DELETE_EXPENSE audit row', async () => {
    const { prisma, tx } = makePrisma();
    (prisma.expense.findFirst as jest.Mock).mockResolvedValue({
      id: EXPENSE_ID,
      houseId: HOUSE_ID,
      category: ExpenseCategory.UTILITIES,
      amount: new Prisma.Decimal(500),
      house: { archivedAt: null },
    });
    const svc = await buildService(prisma);

    const result = await svc.remove(OWNER_ID, EXPENSE_ID);

    expect(result).toEqual({ deleted: true });
    expect(tx.expense.delete).toHaveBeenCalledWith({
      where: { id: EXPENSE_ID },
    });
    const auditArg = tx.auditLog.create.mock.calls[0][0] as {
      data: { action: string; metadata: { amount: string } };
    };
    expect(auditArg.data.action).toBe(OwnerAuditAction.DELETE_EXPENSE);
    expect(auditArg.data.metadata.amount).toBe('500.00');
  });
});
