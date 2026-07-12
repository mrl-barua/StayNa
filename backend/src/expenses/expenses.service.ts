import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { appendAudit, OwnerAuditAction } from '../common/audit';
import { clampPageSize, toCursorPage } from '../common/pagination';
import { PrismaService } from '../prisma/prisma.service';
import {
  CreateExpenseDto,
  ListExpensesQueryDto,
  UpdateExpenseDto,
} from './dto/expenses.dto';

/** Stable list order: newest incurred first, id tiebreak so a cursor never skips. */
const LIST_ORDER = [
  { incurredOn: 'desc' },
  { id: 'desc' },
] satisfies Prisma.ExpenseOrderByWithRelationInput[];

/**
 * Owner-recorded house expenses (repairs, utilities, supplies, taxes, ...),
 * modeled on BillTemplatesService for house-scoped IDOR-safe CRUD. Unlike
 * BillTemplate, an expense has nothing downstream referencing it, so it is
 * hard-deleted rather than deactivated.
 */
@Injectable()
export class ExpensesService {
  constructor(private readonly prisma: PrismaService) {}

  async create(ownerId: string, houseId: string, dto: CreateExpenseDto) {
    const house = await this.assertHouseOwned(ownerId, houseId);
    if (house.archivedAt) {
      throw new ConflictException('Archived houses cannot receive new expenses');
    }
    return this.prisma.$transaction(async (tx) => {
      const expense = await tx.expense.create({
        data: {
          houseId,
          category: dto.category,
          amount: new Prisma.Decimal(dto.amount),
          incurredOn: new Date(dto.incurredOn),
          note: dto.note ?? null,
        },
      });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.CREATE_EXPENSE,
        targetType: 'Expense',
        targetId: expense.id,
        metadata: {
          houseId,
          category: dto.category,
          amount: dto.amount,
          incurredOn: dto.incurredOn,
        },
      });
      return expense;
    });
  }

  /**
   * A house's expense log, newest incurred first, cursor-paginated (the
   * payments envelope: `{ items, nextCursor }`). Optional `category` and
   * `from`/`to` (plain YYYY-MM-DD, narrowing `incurredOn`) filters compose in
   * the same where — all server-side, so no derived-status scan loop is
   * needed (unlike BillsService.listForOwner).
   */
  async list(ownerId: string, houseId: string, query: ListExpensesQueryDto = {}) {
    await this.assertHouseOwned(ownerId, houseId);
    const { category, from, to } = query;
    const limit = clampPageSize(query.limit);
    const where: Prisma.ExpenseWhereInput = {
      houseId,
      ...(category ? { category } : {}),
      ...(from || to
        ? {
            incurredOn: {
              ...(from ? { gte: new Date(from) } : {}),
              ...(to ? { lte: new Date(to) } : {}),
            },
          }
        : {}),
    };
    const rows = await this.prisma.expense.findMany({
      where,
      orderBy: LIST_ORDER,
      // Over-fetch one row to detect whether a further page exists.
      take: limit + 1,
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
    });
    return toCursorPage(rows, limit);
  }

  async update(ownerId: string, expenseId: string, dto: UpdateExpenseDto) {
    const existing = await this.assertExpenseOwned(ownerId, expenseId);
    if (existing.house.archivedAt) {
      throw new ConflictException('Expenses on an archived house are read-only');
    }
    return this.prisma.$transaction(async (tx) => {
      const expense = await tx.expense.update({
        where: { id: expenseId },
        data: {
          category: dto.category,
          amount:
            dto.amount !== undefined ? new Prisma.Decimal(dto.amount) : undefined,
          incurredOn: dto.incurredOn ? new Date(dto.incurredOn) : undefined,
          note: dto.note,
        },
      });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.UPDATE_EXPENSE,
        targetType: 'Expense',
        targetId: expenseId,
        metadata: {
          houseId: existing.houseId,
          categoryFrom: existing.category,
          categoryTo: dto.category ?? existing.category,
          amountFrom: existing.amount.toFixed(2),
          amountTo: (dto.amount !== undefined
            ? new Prisma.Decimal(dto.amount)
            : existing.amount
          ).toFixed(2),
        },
      });
      return expense;
    });
  }

  async remove(ownerId: string, expenseId: string) {
    const existing = await this.assertExpenseOwned(ownerId, expenseId);
    if (existing.house.archivedAt) {
      throw new ConflictException('Expenses on an archived house are read-only');
    }
    return this.prisma.$transaction(async (tx) => {
      await tx.expense.delete({ where: { id: expenseId } });
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.DELETE_EXPENSE,
        targetType: 'Expense',
        targetId: expenseId,
        metadata: {
          houseId: existing.houseId,
          category: existing.category,
          amount: existing.amount.toFixed(2),
        },
      });
      return { deleted: true };
    });
  }

  private async assertHouseOwned(ownerId: string, houseId: string) {
    const house = await this.prisma.boardingHouse.findFirst({
      where: { id: houseId, ownerId },
      select: { id: true, archivedAt: true },
    });
    if (!house) throw new NotFoundException('Boarding house not found');
    return house;
  }

  private async assertExpenseOwned(ownerId: string, expenseId: string) {
    const expense = await this.prisma.expense.findFirst({
      where: { id: expenseId, house: { ownerId } },
      include: { house: { select: { archivedAt: true } } },
    });
    if (!expense) throw new NotFoundException('Expense not found');
    return expense;
  }
}
