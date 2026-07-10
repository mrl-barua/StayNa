/**
 * Unit tests for DueDateRemindersCron.sendDueDateReminders()
 *
 * Fixed Manila date: 2026-06-10 (UTC midnight). Reminder windows:
 *   due 2026-06-12 (+2d)  → BILL_DUE_SOON   (lead is 3 days)
 *   due 2026-06-10 (0d)   → BILL_DUE_TODAY
 *   due 2026-06-08 (-2d)  → BILL_OVERDUE
 *   due 2026-06-20 (+10d) → nothing
 * Dedup is the ReminderLog insert: P2002 = already sent, skip the notification.
 */

import { Prisma } from '@prisma/client';

jest.mock('./manila-date', () => ({
  manilaToday: () => new Date(Date.UTC(2026, 5, 10)), // 2026-06-10
}));

import { DueDateRemindersCron } from './due-date-reminders.cron';

const TENANT_ID = 'tenant-user-1';

function makeP2002(): Prisma.PrismaClientKnownRequestError {
  return new Prisma.PrismaClientKnownRequestError('Unique constraint failed', {
    code: 'P2002',
    clientVersion: 'test',
  });
}

function makeBill(over: {
  id?: string;
  dueDate: Date;
  payments?: { amount: Prisma.Decimal; status: string }[];
  userId?: string | null;
}) {
  return {
    id: over.id ?? 'bill-1',
    description: 'Rent for June 2026',
    amount: new Prisma.Decimal(5000),
    dueDate: over.dueDate,
    payments: over.payments ?? [],
    tenancy: { userId: over.userId === undefined ? TENANT_ID : over.userId },
  };
}

function buildCron(opts: { lockAcquired?: boolean } = {}) {
  const lockQueryRaw = jest
    .fn()
    .mockResolvedValue([{ locked: opts.lockAcquired ?? true }]);
  const prisma = {
    $transaction: jest.fn(
      (cb: (tx: { $queryRaw: jest.Mock }) => Promise<unknown>) =>
        cb({ $queryRaw: lockQueryRaw }),
    ),
    bill: { findMany: jest.fn().mockResolvedValue([]) },
    reminderLog: { create: jest.fn().mockResolvedValue({}) },
  };
  const notifications = { create: jest.fn().mockResolvedValue({}) };
  const cron = new DueDateRemindersCron(prisma as any, notifications as any);
  return { cron, prisma, notifications, lockQueryRaw };
}

describe('DueDateRemindersCron.sendDueDateReminders()', () => {
  it('advisory lock held elsewhere → skips the whole run', async () => {
    const { cron, prisma, notifications } = buildCron({ lockAcquired: false });

    await cron.sendDueDateReminders();

    expect(prisma.bill.findMany).not.toHaveBeenCalled();
    expect(notifications.create).not.toHaveBeenCalled();
  });

  it('claims the ReminderLog slot BEFORE sending, keyed by (billId, type)', async () => {
    const { cron, prisma, notifications } = buildCron();
    prisma.bill.findMany.mockResolvedValue([
      makeBill({ dueDate: new Date(Date.UTC(2026, 5, 12)) }), // due in 2 days
    ]);

    await cron.sendDueDateReminders();

    expect(prisma.reminderLog.create).toHaveBeenCalledWith({
      data: { billId: 'bill-1', type: 'BILL_DUE_SOON' },
    });
    expect(notifications.create).toHaveBeenCalledWith({
      userId: TENANT_ID,
      type: 'BILL_DUE_SOON',
      title: 'Payment due soon',
      body: '"Rent for June 2026" is due in 2 days',
      payload: { billId: 'bill-1' },
    });
    // Insert-first ordering: the dedup claim precedes the send.
    const claimOrder = prisma.reminderLog.create.mock.invocationCallOrder[0];
    const sendOrder = notifications.create.mock.invocationCallOrder[0];
    expect(claimOrder).toBeLessThan(sendOrder);
  });

  it('P2002 on the claim (already sent / concurrent instance) → NO notification, run continues', async () => {
    const { cron, prisma, notifications } = buildCron();
    prisma.bill.findMany.mockResolvedValue([
      makeBill({ id: 'bill-1', dueDate: new Date(Date.UTC(2026, 5, 12)) }),
      makeBill({ id: 'bill-2', dueDate: new Date(Date.UTC(2026, 5, 10)) }),
    ]);
    prisma.reminderLog.create
      .mockRejectedValueOnce(makeP2002()) // bill-1 already reminded
      .mockResolvedValueOnce({}); // bill-2 is fresh

    await cron.sendDueDateReminders();

    expect(notifications.create).toHaveBeenCalledTimes(1);
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        type: 'BILL_DUE_TODAY',
        payload: { billId: 'bill-2' },
      }),
    );
  });

  it('non-P2002 claim errors propagate (never silently drop a reminder)', async () => {
    const { cron, prisma, notifications } = buildCron();
    prisma.bill.findMany.mockResolvedValue([
      makeBill({ dueDate: new Date(Date.UTC(2026, 5, 12)) }),
    ]);
    const dbError = new Error('connection lost');
    prisma.reminderLog.create.mockRejectedValue(dbError);

    await expect(cron.sendDueDateReminders()).rejects.toThrow(dbError);
    expect(notifications.create).not.toHaveBeenCalled();
  });

  it('maps due today → BILL_DUE_TODAY and overdue → BILL_OVERDUE with day count', async () => {
    const { cron, prisma, notifications } = buildCron();
    prisma.bill.findMany.mockResolvedValue([
      makeBill({ id: 'today', dueDate: new Date(Date.UTC(2026, 5, 10)) }),
      makeBill({ id: 'late', dueDate: new Date(Date.UTC(2026, 5, 8)) }),
    ]);

    await cron.sendDueDateReminders();

    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        type: 'BILL_DUE_TODAY',
        body: '"Rent for June 2026" is due today',
      }),
    );
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        type: 'BILL_OVERDUE',
        body: '"Rent for June 2026" is overdue by 2 days',
      }),
    );
  });

  it('outside the lead window or already PAID → no claim, no send', async () => {
    const { cron, prisma, notifications } = buildCron();
    prisma.bill.findMany.mockResolvedValue([
      // Due in 10 days: beyond the 3-day lead.
      makeBill({ id: 'far', dueDate: new Date(Date.UTC(2026, 5, 20)) }),
      // Overdue but fully paid: derived status PAID wins.
      makeBill({
        id: 'paid',
        dueDate: new Date(Date.UTC(2026, 5, 8)),
        payments: [{ amount: new Prisma.Decimal(5000), status: 'ACCEPTED' }],
      }),
    ]);

    await cron.sendDueDateReminders();

    expect(prisma.reminderLog.create).not.toHaveBeenCalled();
    expect(notifications.create).not.toHaveBeenCalled();
  });
});
