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
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { NotificationType } from '../notifications/notification-types';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { BillStatus, withDerivedStatus } from './bill-status';
import { CreateExtraBillDto, VoidBillDto } from './dto/bills.dto';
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
   * Every bill across the owner's non-archived tenancies, newest first, with
   * derived status and tenancy/room context. The optional status filter is
   * computed (status is never stored); powers the owner-wide bills screen and
   * the dashboard's overdue drill-down.
   */
  async listForOwner(ownerId: string, status?: BillStatus) {
    const bills = await this.prisma.bill.findMany({
      where: {
        voidedAt: null,
        tenancy: {
          status: { not: TenancyStatus.ARCHIVED },
          room: { house: { ownerId } },
        },
      },
      orderBy: { dueDate: 'desc' },
      include: {
        payments: { orderBy: { createdAt: 'desc' } },
        tenancy: {
          select: {
            id: true,
            tenantName: true,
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
   * owner's queue and the tenant's view clear. Idempotent guard: re-voiding 409s.
   */
  async voidBill(ownerId: string, billId: string, dto: VoidBillDto) {
    const bill = await this.prisma.bill.findFirst({
      where: { id: billId, tenancy: { room: { house: { ownerId } } } },
      include: {
        tenancy: { select: { userId: true } },
        payments: {
          where: { status: PaymentStatus.PENDING },
          select: { id: true, amount: true },
        },
      },
    });
    if (!bill) throw new NotFoundException('Bill not found');
    if (bill.voidedAt) {
      throw new ConflictException('This bill is already voided');
    }

    const now = new Date();
    const tenantUserId = bill.tenancy.userId;
    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.bill.update({
        where: { id: billId },
        data: { voidedAt: now, voidReason: dto.reason },
      });
      if (bill.payments.length > 0) {
        await tx.paymentSubmission.updateMany({
          where: { billId, status: PaymentStatus.PENDING },
          data: {
            status: PaymentStatus.REJECTED,
            rejectReason: `Bill voided: ${dto.reason}`,
            decidedAt: now,
          },
        });
        if (tenantUserId) {
          await tx.notification.createMany({
            data: bill.payments.map((p) => ({
              userId: tenantUserId,
              type: NotificationType.PAYMENT_DECIDED,
              title: 'Payment rejected',
              body: `Your ₱${p.amount.toString()} payment for "${bill.description}" was rejected: the bill was voided`,
              payload: { paymentId: p.id, billId },
            })),
          });
        }
      }
      return updated;
    });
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
