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

/**
 * DESIGN.md: bill status is never stored — it derives from the approved
 * payment total (unpaid → partial → paid), turning overdue past the due date.
 */
export function withDerivedStatus<T extends BillLike>(bill: T, today: Date) {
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
  if (status !== 'PAID' && bill.dueDate.getTime() < today.getTime()) {
    status = 'OVERDUE';
  }

  return {
    ...bill,
    status,
    approvedTotal,
    pendingTotal: totalWith(PaymentStatus.PENDING),
  };
}
