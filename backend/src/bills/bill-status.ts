import { PaymentStatus, Prisma } from '@prisma/client';

export type BillStatus = 'UNPAID' | 'PARTIAL' | 'PAID' | 'OVERDUE';

interface PaymentLike {
  amount: Prisma.Decimal;
  status: PaymentStatus;
}

interface BillLike {
  amount: Prisma.Decimal;
  dueDate: Date;
  payments: PaymentLike[];
}

const DAY_MS = 24 * 60 * 60 * 1000;

/**
 * DESIGN.md: bill status is never stored — it derives from the approved
 * payment total (unpaid → partial → paid), turning overdue past the due date.
 *
 * `graceDays` (IMPROVEMENTS §7 — per-tenancy payment terms) is forgiveness,
 * never an extension: it shifts ONLY this OVERDUE threshold, the stored
 * `dueDate` is untouched. Defaults to 0, which reproduces the exact prior
 * comparison (`dueDate < today`) — zero behavior change when omitted.
 */
export function withDerivedStatus<T extends BillLike>(
  bill: T,
  today: Date,
  graceDays = 0,
) {
  const totalWith = (status: PaymentStatus) =>
    bill.payments
      .filter((payment) => payment.status === status)
      .reduce((sum, payment) => sum.add(payment.amount), new Prisma.Decimal(0));

  const approvedTotal = totalWith(PaymentStatus.ACCEPTED);
  let status: BillStatus = approvedTotal.gte(bill.amount)
    ? 'PAID'
    : approvedTotal.gt(0)
      ? 'PARTIAL'
      : 'UNPAID';
  const overdueThreshold = bill.dueDate.getTime() + graceDays * DAY_MS;
  if (status !== 'PAID' && overdueThreshold < today.getTime()) {
    status = 'OVERDUE';
  }

  return {
    ...bill,
    status,
    approvedTotal,
    pendingTotal: totalWith(PaymentStatus.PENDING),
  };
}
