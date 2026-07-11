import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  BillType,
  PaymentStatus,
  Prisma,
  Role,
  TenancyStatus,
} from '@prisma/client';
import { appendAudit, OwnerAuditAction } from '../common/audit';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import {
  clampPageSize,
  CursorPageQueryDto,
  toCursorPage,
} from '../common/pagination';
import { NotificationType } from '../notifications/notification-types';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { withDerivedStatus } from './bill-status';
import {
  CreateExtraBillDto,
  OwnerBillsQueryDto,
  VoidBillDto,
} from './dto/bills.dto';
import { manilaToday } from './manila-date';

const OWNER_LIST_INCLUDE = {
  payments: { orderBy: { createdAt: 'desc' } },
  tenancy: {
    select: {
      id: true,
      tenantName: true,
      status: true,
      graceDays: true,
      room: { select: { name: true, house: { select: { name: true } } } },
    },
  },
} satisfies Prisma.BillInclude;

/** Stable list order: newest due first, id tiebreak so a cursor never skips. */
const LIST_ORDER = [
  { dueDate: 'desc' },
  { id: 'desc' },
] satisfies Prisma.BillOrderByWithRelationInput[];

@Injectable()
export class BillsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly subscription: SubscriptionService,
  ) {}

  /** Owner adds a one-off charge (electricity, water, penalty, ...). */
  async createExtra(
    ownerId: string,
    tenancyId: string,
    dto: CreateExtraBillDto,
  ) {
    const tenancy = await this.assertOwned(ownerId, tenancyId);
    if (tenancy.status === TenancyStatus.ARCHIVED) {
      throw new ConflictException(
        'Archived tenancies cannot receive new charges',
      );
    }
    await this.subscription.assertRoomUnlocked(tenancy.roomId);
    const bill = await this.prisma.bill.create({
      data: {
        tenancyId,
        type: BillType.EXTRA,
        description: dto.description,
        amount: new Prisma.Decimal(dto.amount),
        dueDate: new Date(dto.dueDate),
      },
    });
    return withDerivedStatus(
      { ...bill, payments: [] },
      manilaToday(),
      tenancy.graceDays,
    );
  }

  async listForTenancy(ownerId: string, tenancyId: string) {
    const tenancy = await this.assertOwned(ownerId, tenancyId);
    const bills = await this.prisma.bill.findMany({
      where: { tenancyId, voidedAt: null },
      orderBy: { dueDate: 'desc' },
      include: { payments: { orderBy: { createdAt: 'desc' } } },
    });
    const today = manilaToday();
    return bills.map((bill) =>
      withDerivedStatus(bill, today, tenancy.graceDays),
    );
  }

  /**
   * All bills across the logged-in tenant's tenancies, newest due first and
   * cursor-paginated (the payments envelope: `{ items, nextCursor }` where
   * `nextCursor` is the id to pass back for the next page, or `null` on the
   * last page). The list grows monthly forever, hence the cursor.
   */
  async myBills(userId: string, query: CursorPageQueryDto = {}) {
    const limit = clampPageSize(query.limit);
    const bills = await this.prisma.bill.findMany({
      where: { voidedAt: null, tenancy: { userId } },
      orderBy: LIST_ORDER,
      // Over-fetch one row to detect whether a further page exists.
      take: limit + 1,
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
      include: {
        payments: { orderBy: { createdAt: 'desc' } },
        tenancy: { select: { graceDays: true } },
      },
    });
    const today = manilaToday();
    const { items, nextCursor } = toCursorPage(bills, limit);
    return {
      items: items.map((bill) =>
        withDerivedStatus(bill, today, bill.tenancy?.graceDays),
      ),
      nextCursor,
    };
  }

  /**
   * Every bill across the owner's tenancies — ARCHIVED ones included, since a
   * moved-out tenant's unpaid bills are collections targets — newest first,
   * with derived status and tenancy/room context (tenancy.status lets the app
   * label moved-out debtors). The optional status filter is computed (status
   * is never stored); powers the owner-wide bills screen and the dashboard's
   * overdue drill-down. Optional `from`/`to` (plain YYYY-MM-DD, validated at
   * the DTO) narrow by due date and `houseId` by house — a foreign houseId
   * simply matches nothing since the ownerId scope stays in the same where.
   *
   * Cursor-paginated (the payments envelope: `{ items, nextCursor }`).
   * Because `status` derives post-fetch, a filtered page scans raw batches —
   * advancing the DB cursor batch by batch — until a full page of MATCHING
   * bills (plus one sentinel) is collected or the stream ends. The returned
   * `nextCursor` is the last returned bill's id, which is a valid resume
   * point in the raw `(dueDate desc, id desc)` stream since matching bills
   * are a subsequence of it.
   */
  async listForOwner(ownerId: string, query: OwnerBillsQueryDto = {}) {
    const { status, from, to, houseId } = query;
    const limit = clampPageSize(query.limit);
    const where: Prisma.BillWhereInput = {
      voidedAt: null,
      tenancy: {
        room: { ...(houseId ? { houseId } : {}), house: { ownerId } },
      },
      ...(from || to
        ? {
            dueDate: {
              ...(from ? { gte: new Date(from) } : {}),
              ...(to ? { lte: new Date(to) } : {}),
            },
          }
        : {}),
    };

    const today = manilaToday();
    type Derived = ReturnType<
      typeof withDerivedStatus<
        Prisma.BillGetPayload<{ include: typeof OWNER_LIST_INCLUDE }>
      >
    >;
    const matched: Derived[] = [];
    let cursor = query.cursor ?? null;
    // One iteration when unfiltered (the batch is exact); with a derived
    // status filter, keep scanning until limit+1 matches or a short batch.
    for (;;) {
      const batch = await this.prisma.bill.findMany({
        where,
        orderBy: LIST_ORDER,
        // Over-fetch one row to detect whether a further page exists.
        take: limit + 1,
        ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
        include: OWNER_LIST_INCLUDE,
      });
      const withStatus = batch.map((bill) =>
        withDerivedStatus(bill, today, bill.tenancy?.graceDays),
      );
      matched.push(
        ...(status
          ? withStatus.filter((bill) => bill.status === status)
          : withStatus),
      );
      // Short batch = stream exhausted; unfiltered = single exact fetch.
      if (batch.length < limit + 1 || !status || matched.length > limit) break;
      cursor = batch[batch.length - 1].id;
    }
    return toCursorPage(matched, limit);
  }

  /** Bill with payment history; visible to the bill's tenant and the house owner. */
  async detail(user: AuthUser, billId: string) {
    const bill = await this.prisma.bill.findFirst({
      where: {
        id: billId,
        voidedAt: null,
        tenancy:
          user.role === Role.OWNER
            ? { room: { house: { ownerId: user.id } } }
            : { userId: user.id },
      },
      include: {
        payments: { orderBy: { createdAt: 'desc' } },
        tenancy: {
          select: {
            id: true,
            tenantName: true,
            graceDays: true,
            room: {
              select: { name: true, house: { select: { name: true } } },
            },
          },
        },
      },
    });
    if (!bill) throw new NotFoundException('Bill not found');
    return withDerivedStatus(bill, manilaToday(), bill.tenancy?.graceDays);
  }

  /**
   * Void (cancel) a bill — the correction path. The bill and its payments drop
   * out of every ledger/list read (filtered on `voidedAt`); the rows and proofs
   * are retained for audit. Any PENDING submissions are auto-rejected so the
   * owner's queue and the tenant's view clear. Idempotent guard: re-voiding
   * 409s — the transition is a conditional `updateMany` INSIDE the transaction,
   * so of two concurrent voids exactly one wins and the auto-reject
   * notifications fire exactly once.
   *
   * Accepts an optional `tx` so callers (e.g. an owner cancelling a CONFIRMED
   * order) can void the bill atomically with their own writes; defaults to a
   * transaction of its own.
   */
  async voidBill(
    ownerId: string,
    billId: string,
    dto: VoidBillDto,
    tx?: Prisma.TransactionClient,
  ) {
    const bill = await this.prisma.bill.findFirst({
      where: { id: billId, tenancy: { room: { house: { ownerId } } } },
      select: {
        id: true,
        description: true,
        voidedAt: true,
        tenancy: { select: { userId: true } },
      },
    });
    if (!bill) throw new NotFoundException('Bill not found');
    if (bill.voidedAt) {
      // Fast path; the conditional update below is the authoritative guard.
      throw new ConflictException('This bill is already voided');
    }

    const now = new Date();
    const tenantUserId = bill.tenancy.userId;
    const run = async (txc: Prisma.TransactionClient) => {
      // Conditional transition: count 0 means another void won the race.
      const { count } = await txc.bill.updateMany({
        where: { id: billId, voidedAt: null },
        data: { voidedAt: now, voidReason: dto.reason },
      });
      if (count === 0) {
        throw new ConflictException('This bill is already voided');
      }
      // Audit inside the same transaction: the void and its trail commit
      // together, and only the race winner writes one.
      await appendAudit(txc, {
        actorId: ownerId,
        action: OwnerAuditAction.VOID_BILL,
        targetType: 'Bill',
        targetId: billId,
        metadata: { reason: dto.reason },
      });
      const pending = await txc.paymentSubmission.findMany({
        where: { billId, status: PaymentStatus.PENDING },
        select: { id: true, amount: true },
      });
      if (pending.length > 0) {
        await txc.paymentSubmission.updateMany({
          where: { billId, status: PaymentStatus.PENDING },
          data: {
            status: PaymentStatus.REJECTED,
            rejectReason: `Bill voided: ${dto.reason}`,
            decidedAt: now,
          },
        });
        if (tenantUserId) {
          await txc.notification.createMany({
            data: pending.map((p) => ({
              userId: tenantUserId,
              type: NotificationType.PAYMENT_DECIDED,
              title: 'Payment rejected',
              body: `Your ₱${p.amount.toString()} payment for "${bill.description}" was rejected: the bill was voided`,
              payload: { paymentId: p.id, billId },
            })),
          });
        }
      }
      return txc.bill.findUniqueOrThrow({ where: { id: billId } });
    };
    return tx ? run(tx) : this.prisma.$transaction(run);
  }

  /**
   * Create the bill for a confirmed order. One ORDER bill per order (the unique
   * `orderId` link), due today (Manila). Called by OrdersService.confirm.
   *
   * Accepts an optional `tx` transaction client so the bill create can
   * participate in the same atomic transaction as the order status update.
   * Defaults to the service's own prisma client for standalone use.
   */
  async createOrderBill(
    tenancyId: string,
    orderId: string,
    description: string,
    amount: Prisma.Decimal,
    tx: Prisma.TransactionClient = this.prisma,
  ) {
    return tx.bill.create({
      data: {
        tenancyId,
        orderId,
        type: BillType.ORDER,
        description,
        amount,
        dueDate: manilaToday(),
      },
    });
  }

  private async assertOwned(ownerId: string, tenancyId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, room: { house: { ownerId } } },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    return tenancy;
  }
}
