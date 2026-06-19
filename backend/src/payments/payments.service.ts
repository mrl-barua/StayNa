import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PaymentStatus, Prisma } from '@prisma/client';
import { withDerivedStatus } from '../bills/bill-status';
import { manilaToday } from '../bills/manila-date';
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
            room: { select: { house: { select: { ownerId: true } } } },
          },
        },
      },
    });
    if (!bill) throw new NotFoundException('Bill not found');

    const { status } = withDerivedStatus(bill, manilaToday());
    if (status === 'PAID') {
      throw new ConflictException('This bill is already fully paid');
    }

    const proofPath = await this.uploads.saveImage(proof, 'proofs');
    const submission = await this.prisma.paymentSubmission.create({
      data: {
        billId,
        amount: new Prisma.Decimal(dto.amount),
        proofPath,
      },
    });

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
    const updated = await this.prisma.paymentSubmission.update({
      where: { id: paymentId },
      data: { status: PaymentStatus.ACCEPTED, decidedAt: new Date() },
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
    const updated = await this.prisma.paymentSubmission.update({
      where: { id: paymentId },
      data: {
        status: PaymentStatus.REJECTED,
        rejectReason: dto.reason,
        decidedAt: new Date(),
      },
      include: REVIEW_INCLUDE,
    });
    await this.notifyTenant(
      payment,
      'Payment rejected',
      `Your ₱${payment.amount.toString()} payment for "${payment.bill.description}" was rejected: ${dto.reason}`,
    );
    return updated;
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
