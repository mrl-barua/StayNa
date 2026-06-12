import { PaymentStatus, Prisma } from '@prisma/client';
import { withDerivedStatus } from './bill-status';

const TODAY = new Date(Date.UTC(2026, 5, 12)); // 2026-06-12

function bill(
  amount: number,
  dueDate: string,
  payments: { amount: number; status: PaymentStatus }[] = [],
) {
  return {
    amount: new Prisma.Decimal(amount),
    dueDate: new Date(dueDate),
    payments: payments.map((p) => ({
      amount: new Prisma.Decimal(p.amount),
      status: p.status,
    })),
  };
}

describe('withDerivedStatus', () => {
  it('is UNPAID with no accepted payments before the due date', () => {
    const result = withDerivedStatus(bill(3000, '2026-06-20'), TODAY);
    expect(result.status).toBe('UNPAID');
    expect(result.approvedTotal.toNumber()).toBe(0);
  });

  it('ignores pending and rejected payments', () => {
    const result = withDerivedStatus(
      bill(3000, '2026-06-20', [
        { amount: 3000, status: PaymentStatus.PENDING },
        { amount: 3000, status: PaymentStatus.REJECTED },
      ]),
      TODAY,
    );
    expect(result.status).toBe('UNPAID');
    expect(result.pendingTotal.toNumber()).toBe(3000);
  });

  it('is PARTIAL when accepted total is below the amount', () => {
    const result = withDerivedStatus(
      bill(3000, '2026-06-20', [
        { amount: 1000, status: PaymentStatus.ACCEPTED },
      ]),
      TODAY,
    );
    expect(result.status).toBe('PARTIAL');
    expect(result.approvedTotal.toNumber()).toBe(1000);
  });

  it('is PAID when accepted payments cover the amount', () => {
    const result = withDerivedStatus(
      bill(3000, '2026-06-20', [
        { amount: 1000, status: PaymentStatus.ACCEPTED },
        { amount: 2000, status: PaymentStatus.ACCEPTED },
      ]),
      TODAY,
    );
    expect(result.status).toBe('PAID');
  });

  it('turns OVERDUE past the due date unless paid', () => {
    expect(withDerivedStatus(bill(3000, '2026-06-11'), TODAY).status).toBe(
      'OVERDUE',
    );
    expect(
      withDerivedStatus(
        bill(3000, '2026-06-11', [
          { amount: 1000, status: PaymentStatus.ACCEPTED },
        ]),
        TODAY,
      ).status,
    ).toBe('OVERDUE');
    expect(
      withDerivedStatus(
        bill(3000, '2026-06-11', [
          { amount: 3000, status: PaymentStatus.ACCEPTED },
        ]),
        TODAY,
      ).status,
    ).toBe('PAID');
  });

  it('is not overdue on the due date itself', () => {
    expect(withDerivedStatus(bill(3000, '2026-06-12'), TODAY).status).toBe(
      'UNPAID',
    );
  });
});
