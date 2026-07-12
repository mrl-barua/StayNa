import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PaymentStatus, Prisma, Role, Tier } from '@prisma/client';
import { manilaToday } from '../bills/manila-date';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { PrismaService } from '../prisma/prisma.service';

export interface StatementEntry {
  /** YYYY-MM-DD */
  date: string;
  description: string;
  /** ₱ amount as a fixed 2-dp string, or null when this row isn't a charge. */
  charge: string | null;
  payment: string | null;
  /** Running balance owed after this row. */
  balance: string;
}

export interface StatementData {
  house: { name: string; address: string };
  ownerName: string;
  tenantName: string;
  roomName: string;
  period: { from: string; to: string };
  openingBalance: string;
  entries: StatementEntry[];
  totals: { charges: string; payments: string };
  closingBalance: string;
  /** Informational — never part of the running balance. */
  memos: {
    depositHeld: string;
    advanceHeld: string;
    pending: { count: number; total: string };
  };
  /** ISO timestamp the statement was produced. */
  generatedAt: string;
}

const ZERO = new Prisma.Decimal(0);
const ymd = (d: Date) => d.toISOString().slice(0, 10);
const sum = (xs: Prisma.Decimal[]) => xs.reduce((a, b) => a.plus(b), ZERO);

/** Shared select for both buildStatement (owner/tenant/admin) and myStatement (tenant-only). */
const STATEMENT_TENANCY_SELECT = {
  tenantName: true,
  moveIn: true,
  depositHeld: true,
  advanceHeld: true,
  room: {
    select: {
      name: true,
      house: {
        select: {
          name: true,
          address: true,
          owner: { select: { name: true, tier: true } },
        },
      },
    },
  },
} satisfies Prisma.TenancySelect;

type StatementTenancy = Prisma.TenancyGetPayload<{
  select: typeof STATEMENT_TENANCY_SELECT;
}>;

@Injectable()
export class StatementsService {
  constructor(private readonly prisma: PrismaService) {}

  /**
   * Build a tenancy's ledger for [from, to] (inclusive). Charges are dated by
   * bill dueDate, payments by decidedAt; opening balance carries everything
   * before `from`. Access is owner/tenant/admin-scoped and gated on the
   * owner's PRO tier. All money is Decimal arithmetic.
   */
  async buildStatement(
    viewer: AuthUser,
    tenancyId: string,
    fromArg?: string,
    toArg?: string,
  ): Promise<StatementData> {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: {
        id: tenancyId,
        ...(viewer.role === Role.OWNER
          ? { room: { house: { ownerId: viewer.id } } }
          : viewer.role === Role.TENANT
            ? { userId: viewer.id }
            : {}),
      },
      select: STATEMENT_TENANCY_SELECT,
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');

    // Pro gate: the owner of the tenancy must be on PRO. Admin bypasses.
    if (viewer.role !== Role.ADMIN && tenancy.room.house.owner.tier !== Tier.PRO) {
      throw new ForbiddenException(
        'Statement of Account is a Pro feature. Upgrade to Pro to generate statements.',
      );
    }

    return this.computeStatement(tenancy, tenancyId, fromArg, toArg);
  }

  /**
   * A tenant's own statement, NOT tier-gated — like the payment receipt
   * (`PaymentsService.receiptForUser`), tenant-facing artifacts stay free
   * regardless of the owner's plan. Deliberately a separate method/path from
   * `buildStatement` rather than widening its gate: only reachable for the
   * caller's own tenancy (scoped by `userId`), never the owner/admin view.
   */
  async myStatement(
    tenantUserId: string,
    tenancyId: string,
    fromArg?: string,
    toArg?: string,
  ): Promise<StatementData> {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, userId: tenantUserId },
      select: STATEMENT_TENANCY_SELECT,
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');

    return this.computeStatement(tenancy, tenancyId, fromArg, toArg);
  }

  /** Shared ledger builder once the tenancy has been fetched and access-checked. */
  private async computeStatement(
    tenancy: StatementTenancy,
    tenancyId: string,
    fromArg?: string,
    toArg?: string,
  ): Promise<StatementData> {
    const from = fromArg ? this.parseDate(fromArg, 'from') : tenancy.moveIn;
    const to = toArg ? this.parseDate(toArg, 'to') : manilaToday();
    if (from > to) {
      throw new BadRequestException('`from` must be on or before `to`.');
    }
    // Exclusive upper bound (start of the day after `to`) so a payment whose
    // decidedAt carries an intraday time still counts on its calendar date.
    const toEnd = new Date(to);
    toEnd.setUTCDate(toEnd.getUTCDate() + 1);

    const bills = await this.prisma.bill.findMany({
      where: { tenancyId, voidedAt: null },
      select: { description: true, amount: true, dueDate: true },
    });
    const payments = await this.prisma.paymentSubmission.findMany({
      where: {
        bill: { tenancyId, voidedAt: null },
        status: { in: [PaymentStatus.ACCEPTED, PaymentStatus.PENDING] },
      },
      select: {
        amount: true,
        status: true,
        decidedAt: true,
        createdAt: true,
      },
    });

    const accepted = payments.filter(
      (p) => p.status === PaymentStatus.ACCEPTED && p.decidedAt != null,
    );

    // Opening balance: everything strictly before `from`.
    const openingCharges = sum(
      bills.filter((b) => b.dueDate < from).map((b) => b.amount),
    );
    const openingPayments = sum(
      accepted.filter((p) => p.decidedAt! < from).map((p) => p.amount),
    );
    const openingBalance = openingCharges.minus(openingPayments);

    // In-range rows.
    type Raw = {
      date: Date;
      description: string;
      charge: Prisma.Decimal | null;
      payment: Prisma.Decimal | null;
      order: number;
    };
    const raw: Raw[] = [];
    for (const b of bills) {
      if (b.dueDate >= from && b.dueDate < toEnd) {
        raw.push({
          date: b.dueDate,
          description: b.description,
          charge: b.amount,
          payment: null,
          order: 0,
        });
      }
    }
    for (const p of accepted) {
      if (p.decidedAt! >= from && p.decidedAt! < toEnd) {
        raw.push({
          date: p.decidedAt!,
          description: 'Payment received',
          charge: null,
          payment: p.amount,
          order: 1,
        });
      }
    }
    // Date order; charges before payments on the same day.
    raw.sort(
      (a, b) => a.date.getTime() - b.date.getTime() || a.order - b.order,
    );

    let balance = openingBalance;
    const entries: StatementEntry[] = raw.map((r) => {
      balance = r.charge ? balance.plus(r.charge) : balance.minus(r.payment!);
      return {
        date: ymd(r.date),
        description: r.description,
        charge: r.charge ? r.charge.toFixed(2) : null,
        payment: r.payment ? r.payment.toFixed(2) : null,
        balance: balance.toFixed(2),
      };
    });

    const totalCharges = sum(
      raw.filter((r) => r.charge).map((r) => r.charge!),
    );
    const totalPayments = sum(
      raw.filter((r) => r.payment).map((r) => r.payment!),
    );
    const closingBalance = openingBalance.plus(totalCharges).minus(totalPayments);

    // Pending payments in range — memo only.
    const pendingInRange = payments.filter(
      (p) =>
        p.status === PaymentStatus.PENDING &&
        p.createdAt >= from &&
        p.createdAt < toEnd,
    );

    return {
      house: {
        name: tenancy.room.house.name,
        address: tenancy.room.house.address,
      },
      ownerName: tenancy.room.house.owner.name,
      tenantName: tenancy.tenantName,
      roomName: tenancy.room.name,
      period: { from: ymd(from), to: ymd(to) },
      openingBalance: openingBalance.toFixed(2),
      entries,
      totals: {
        charges: totalCharges.toFixed(2),
        payments: totalPayments.toFixed(2),
      },
      closingBalance: closingBalance.toFixed(2),
      memos: {
        depositHeld: tenancy.depositHeld.toFixed(2),
        advanceHeld: tenancy.advanceHeld.toFixed(2),
        pending: {
          count: pendingInRange.length,
          total: sum(pendingInRange.map((p) => p.amount)).toFixed(2),
        },
      },
      generatedAt: new Date().toISOString(),
    };
  }

  /** Parse a YYYY-MM-DD query param to a UTC-midnight Date (matches @db.Date). */
  private parseDate(value: string, field: string): Date {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) {
      throw new BadRequestException(`\`${field}\` must be a YYYY-MM-DD date.`);
    }
    const date = new Date(`${value}T00:00:00.000Z`);
    if (Number.isNaN(date.getTime())) {
      throw new BadRequestException(`\`${field}\` is not a valid date.`);
    }
    return date;
  }
}
