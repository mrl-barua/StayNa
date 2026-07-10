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
    return withDerivedStatus({ ...bill, payments: [] }, manilaToday());
  }

  async listForTenancy(ownerId: string, tenancyId: string) {
    await this.assertOwned(ownerId, tenancyId);
    const bills = await this.prisma.bill.findMany({
      where: { tenancyId, voidedAt: null },
      orderBy: { dueDate: 'desc' },
      include: { payments: { orderBy: { createdAt: 'desc' } } },
    });
    const today = manilaToday();
    return bills.map((bill) => withDerivedStatus(bill, today));
  }

  /** All bills across the logged-in tenant's tenancies. */
  async myBills(userId: string) {
    const bills = await this.prisma.bill.findMany({
      where: { voidedAt: null, tenancy: { userId } },
      orderBy: { dueDate: 'desc' },
      include: { payments: { orderBy: { createdAt: 'desc' } } },
    });
    const today = manilaToday();
    return bills.map((bill) => withDerivedStatus(bill, today));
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
   */
  async listForOwner(ownerId: string, query: OwnerBillsQueryDto = {}) {
    const { status, from, to, houseId } = query;
    const bills = await this.prisma.bill.findMany({
      where: {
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
      },
      orderBy: { dueDate: 'desc' },
      include: {
        payments: { orderBy: { createdAt: 'desc' } },
        tenancy: {
          select: {
            id: true,
            tenantName: true,
            status: true,
            room: { select: { name: true, house: { select: { name: true } } } },
          },
        },
      },
    });
    const today = manilaToday();
    const withStatus = bills.map((bill) => withDerivedStatus(bill, today));
    return status
      ? withStatus.filter((bill) => bill.status === status)
      : withStatus;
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
            room: {
              select: { name: true, house: { select: { name: true } } },
            },
          },
        },
      },
    });
    if (!bill) throw new NotFoundException('Bill not found');
    return withDerivedStatus(bill, manilaToday());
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
