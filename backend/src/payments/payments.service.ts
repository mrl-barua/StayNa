import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PaymentStatus, Prisma, Role } from '@prisma/client';
import { withDerivedStatus } from '../bills/bill-status';
import { manilaDateString, manilaToday } from '../bills/manila-date';
import { appendAudit, OwnerAuditAction } from '../common/audit';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { UploadsService } from '../uploads/uploads.service';
import {
  ListPaymentsQueryDto,
  RejectPaymentDto,
  SubmitPaymentDto,
} from './dto/payments.dto';

const DEFAULT_PAGE_SIZE = 20;
const MAX_PAGE_SIZE = 100;

const REVIEW_INCLUDE = {
  bill: {
    select: {
      id: true,
      type: true,
      description: true,
      amount: true,
      dueDate: true,
      period: true,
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
  },
} satisfies Prisma.PaymentSubmissionInclude;

/** Data needed to render a payment receipt PDF (see receipt-pdf.ts). */
export interface ReceiptData {
  paymentId: string;
  /** ₱ amount as a fixed 2-dp string. */
  amount: string;
  /** YYYY-MM-DD, Manila calendar date the payment was accepted. */
  decidedAt: string;
  tenantName: string;
  roomName: string;
  houseName: string;
  bill: {
    type: string;
    description: string;
    /** YYYY-MM-DD */
    dueDate: string;
    period: string | null;
  };
  /** True for the deposit/advance-applied-at-move-out sentinel row. */
  isDepositSettlement: boolean;
  /** ISO timestamp the receipt was generated. */
  generatedAt: string;
}

@Injectable()
export class PaymentsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly uploads: UploadsService,
    private readonly notifications: NotificationsService,
  ) {}

  /** Tenant submits a (possibly partial) payment with a proof photo. */
  async submit(
    userId: string,
    billId: string,
    dto: SubmitPaymentDto,
    proof: Express.Multer.File,
  ) {
    const bill = await this.prisma.bill.findFirst({
      where: { id: billId, voidedAt: null, tenancy: { userId } },
      include: {
        payments: true,
        tenancy: {
          select: {
            tenantName: true,
            graceDays: true,
            room: { select: { house: { select: { ownerId: true } } } },
          },
        },
      },
    });
    if (!bill) throw new NotFoundException('Bill not found');

    const { status } = withDerivedStatus(
      bill,
      manilaToday(),
      bill.tenancy?.graceDays,
    );
    if (status === 'PAID') {
      throw new ConflictException('This bill is already fully paid');
    }

    const proofPath = await this.uploads.saveImage(proof, 'proofs');
    let submission;
    try {
      submission = await this.prisma.paymentSubmission.create({
        data: {
          billId,
          amount: new Prisma.Decimal(dto.amount),
          proofPath,
        },
      });
    } catch (e) {
      // The DB row never landed — reclaim the stored proof (best-effort).
      await this.uploads.deleteImage(proofPath);
      throw e;
    }

    await this.notifications.create({
      userId: bill.tenancy.room.house.ownerId,
      type: NotificationType.PAYMENT_SUBMITTED,
      title: 'New payment proof',
      body: `${bill.tenancy.tenantName} submitted ₱${dto.amount} for "${bill.description}"`,
      payload: { paymentId: submission.id, billId },
    });

    return submission;
  }

  /**
   * Owner's review queue across all houses, newest first and cursor-paginated.
   * Preserves the ownership scope (only the caller's houses) and the optional
   * `status` filter. Returns an envelope `{ items, nextCursor }` where
   * `nextCursor` is the id to pass back for the next page, or `null` when the
   * last page has been reached. Ordering is `(createdAt desc, id desc)` so the
   * cursor (a submission id) is stable even when timestamps tie.
   */
  async listForOwner(ownerId: string, query: ListPaymentsQueryDto = {}) {
    const limit = Math.min(
      Math.max(query.limit ?? DEFAULT_PAGE_SIZE, 1),
      MAX_PAGE_SIZE,
    );

    const rows = await this.prisma.paymentSubmission.findMany({
      where: {
        bill: { voidedAt: null, tenancy: { room: { house: { ownerId } } } },
        ...(query.status ? { status: query.status } : {}),
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      // Over-fetch one row to detect whether a further page exists.
      take: limit + 1,
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
      include: REVIEW_INCLUDE,
    });

    const hasMore = rows.length > limit;
    const items = hasMore ? rows.slice(0, limit) : rows;
    const nextCursor = hasMore ? items[items.length - 1].id : null;

    return { items, nextCursor };
  }

  async accept(ownerId: string, paymentId: string) {
    const payment = await this.assertPendingAndOwned(ownerId, paymentId);
    // Decision + audit row commit together: an accepted payment without its
    // audit trail (or vice versa) can't happen.
    await this.prisma.$transaction(async (tx) => {
      await this.decide(
        paymentId,
        { status: PaymentStatus.ACCEPTED, decidedAt: new Date() },
        tx,
      );
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.ACCEPT_PAYMENT,
        targetType: 'PaymentSubmission',
        targetId: paymentId,
        metadata: {
          billId: payment.bill.id,
          amount: payment.amount.toString(),
        },
      });
    });
    // Notify only after the transition actually happened (decide() 409s the
    // loser of a concurrent accept/reject race).
    const updated = await this.prisma.paymentSubmission.findUniqueOrThrow({
      where: { id: paymentId },
      include: REVIEW_INCLUDE,
    });
    await this.notifyTenant(
      payment,
      'Payment accepted',
      `Your ₱${payment.amount.toString()} payment for "${payment.bill.description}" was accepted`,
    );
    return updated;
  }

  async reject(ownerId: string, paymentId: string, dto: RejectPaymentDto) {
    const payment = await this.assertPendingAndOwned(ownerId, paymentId);
    await this.prisma.$transaction(async (tx) => {
      await this.decide(
        paymentId,
        {
          status: PaymentStatus.REJECTED,
          rejectReason: dto.reason,
          decidedAt: new Date(),
        },
        tx,
      );
      await appendAudit(tx, {
        actorId: ownerId,
        action: OwnerAuditAction.REJECT_PAYMENT,
        targetType: 'PaymentSubmission',
        targetId: paymentId,
        metadata: {
          billId: payment.bill.id,
          amount: payment.amount.toString(),
          reason: dto.reason,
        },
      });
    });
    const updated = await this.prisma.paymentSubmission.findUniqueOrThrow({
      where: { id: paymentId },
      include: REVIEW_INCLUDE,
    });
    await this.notifyTenant(
      payment,
      'Payment rejected',
      `Your ₱${payment.amount.toString()} payment for "${payment.bill.description}" was rejected: ${dto.reason}`,
    );
    return updated;
  }

  /**
   * One payment submission by id, in the same shape as the owner list items —
   * resolves notification deep-links. Owner-scoped through
   * bill→tenancy→room→house; admins see any (the statements pattern).
   */
  async detail(user: AuthUser, paymentId: string) {
    const payment = await this.prisma.paymentSubmission.findFirst({
      where: {
        id: paymentId,
        bill: {
          voidedAt: null,
          ...(user.role === Role.ADMIN
            ? {}
            : { tenancy: { room: { house: { ownerId: user.id } } } }),
        },
      },
      include: REVIEW_INCLUDE,
    });
    if (!payment) throw new NotFoundException('Payment not found');
    return payment;
  }

  /**
   * Data for a payment's receipt PDF. Unlike `detail()` this is also reachable
   * by the paying tenant (scoped through bill→tenancy.userId), since the
   * receipt is the free-tier counterpart to the (PRO-gated) Statement of
   * Account. Owner-scoped through bill→tenancy→room→house.ownerId; admins see
   * any. Only ACCEPTED payments have a receipt.
   */
  async receiptForUser(user: AuthUser, paymentId: string): Promise<ReceiptData> {
    const payment = await this.prisma.paymentSubmission.findFirst({
      where: {
        id: paymentId,
        bill: {
          voidedAt: null,
          ...(user.role === Role.ADMIN
            ? {}
            : user.role === Role.OWNER
              ? { tenancy: { room: { house: { ownerId: user.id } } } }
              : { tenancy: { userId: user.id } }),
        },
      },
      include: REVIEW_INCLUDE,
    });
    if (!payment) throw new NotFoundException('Payment not found');
    if (payment.status !== PaymentStatus.ACCEPTED || !payment.decidedAt) {
      throw new ConflictException(
        'Receipts are only available for accepted payments',
      );
    }

    return {
      paymentId: payment.id,
      amount: payment.amount.toFixed(2),
      decidedAt: manilaDateString(payment.decidedAt),
      tenantName: payment.bill.tenancy.tenantName,
      roomName: payment.bill.tenancy.room.name,
      houseName: payment.bill.tenancy.room.house.name,
      bill: {
        type: payment.bill.type,
        description: payment.bill.description,
        dueDate: payment.bill.dueDate.toISOString().slice(0, 10),
        period: payment.bill.period,
      },
      isDepositSettlement: payment.proofPath === 'deposit-settlement',
      generatedAt: new Date().toISOString(),
    };
  }

  /**
   * Conditional PENDING → decided transition. `updateMany` filtered on the
   * current status makes the check-and-write atomic: of two concurrent
   * decisions exactly one matches a still-PENDING row; the other gets 0 rows
   * and a 409, so double decisions (and double notifications) cannot happen.
   */
  private async decide(
    paymentId: string,
    data: Prisma.PaymentSubmissionUpdateManyMutationInput,
    tx: Pick<Prisma.TransactionClient, 'paymentSubmission'> = this.prisma,
  ) {
    const { count } = await tx.paymentSubmission.updateMany({
      where: { id: paymentId, status: PaymentStatus.PENDING },
      data,
    });
    if (count === 0) {
      throw new ConflictException('This payment has already been decided');
    }
  }

  private async assertPendingAndOwned(ownerId: string, paymentId: string) {
    const payment = await this.prisma.paymentSubmission.findFirst({
      where: {
        id: paymentId,
        bill: { voidedAt: null, tenancy: { room: { house: { ownerId } } } },
      },
      include: {
        bill: {
          select: {
            id: true,
            description: true,
            tenancy: { select: { userId: true } },
          },
        },
      },
    });
    if (!payment) throw new NotFoundException('Payment not found');
    if (payment.status !== PaymentStatus.PENDING) {
      throw new ConflictException('This payment has already been decided');
    }
    return payment;
  }

  private async notifyTenant(
    payment: {
      id: string;
      bill: { id: string; tenancy: { userId: string | null } };
    },
    title: string,
    body: string,
  ) {
    if (!payment.bill.tenancy.userId) return; // tenant never registered
    await this.notifications.create({
      userId: payment.bill.tenancy.userId,
      type: NotificationType.PAYMENT_DECIDED,
      title,
      body,
      payload: { paymentId: payment.id, billId: payment.bill.id },
    });
  }
}
