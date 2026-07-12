/**
 * Unit tests for MonthlyReportEmailCron.sendMonthlyReports().
 *
 * Fixed Manila "today" = 2026-07-15, so the prior calendar month is June 2026
 * (from 2026-06-01 to 2026-06-30).
 */

jest.mock('../bills/manila-date', () => ({
  manilaToday: () => new Date(Date.UTC(2026, 6, 15)), // 2026-07-15
}));

jest.mock('./reports-xlsx', () => ({
  renderRevenueXlsx: jest.fn().mockResolvedValue(Buffer.from('revenue-xlsx')),
  renderArrearsXlsx: jest.fn().mockResolvedValue(Buffer.from('arrears-xlsx')),
}));

import { Role, Tier } from '@prisma/client';
import { MonthlyReportEmailCron } from './monthly-report-email.cron';
import { renderArrearsXlsx, renderRevenueXlsx } from './reports-xlsx';

function buildCron(opts: {
  lockAcquired?: boolean;
  emailEnabled?: boolean;
  owners?: { id: string; email: string; name: string }[];
} = {}) {
  const lockQueryRaw = jest
    .fn()
    .mockResolvedValue([{ locked: opts.lockAcquired ?? true }]);
  const prisma = {
    $transaction: jest.fn(
      (cb: (tx: { $queryRaw: jest.Mock }) => Promise<unknown>) =>
        cb({ $queryRaw: lockQueryRaw }),
    ),
    user: { findMany: jest.fn().mockResolvedValue(opts.owners ?? []) },
  };
  const reports = {
    revenue: jest.fn().mockResolvedValue({ months: [] }),
    arrears: jest.fn().mockResolvedValue({ houses: [] }),
  };
  const email = {
    enabled: opts.emailEnabled ?? true,
    send: jest.fn().mockResolvedValue(undefined),
  };
  const cron = new MonthlyReportEmailCron(
    prisma as any,
    reports as any,
    email as any,
  );
  return { cron, prisma, reports, email };
}

describe('MonthlyReportEmailCron.sendMonthlyReports()', () => {
  beforeEach(() => jest.clearAllMocks());

  it('SMTP not configured -> logged no-op, no owners queried, nothing sent', async () => {
    const { cron, prisma, email } = buildCron({ emailEnabled: false });

    await cron.sendMonthlyReports();

    expect(prisma.user.findMany).not.toHaveBeenCalled();
    expect(email.send).not.toHaveBeenCalled();
  });

  it('advisory lock held elsewhere -> skips the whole run', async () => {
    const { cron, prisma, email } = buildCron({ lockAcquired: false });

    await cron.sendMonthlyReports();

    expect(prisma.user.findMany).not.toHaveBeenCalled();
    expect(email.send).not.toHaveBeenCalled();
  });

  it('queries active, opted-in, PRO owners only', async () => {
    const { cron, prisma } = buildCron({ owners: [] });

    await cron.sendMonthlyReports();

    expect(prisma.user.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: {
          role: Role.OWNER,
          active: true,
          monthlyReportEmails: true,
          tier: Tier.PRO,
        },
      }),
    );
  });

  it('mails each owner the prior-month revenue + current arrears XLSX', async () => {
    const { cron, reports, email } = buildCron({
      owners: [{ id: 'o1', email: 'o1@x.com', name: 'Maria' }],
    });

    await cron.sendMonthlyReports();

    expect(reports.revenue).toHaveBeenCalledWith('o1', {
      from: '2026-06-01',
      to: '2026-06-30',
    });
    expect(reports.arrears).toHaveBeenCalledWith('o1');
    expect(renderRevenueXlsx).toHaveBeenCalled();
    expect(renderArrearsXlsx).toHaveBeenCalled();

    expect(email.send).toHaveBeenCalledWith(
      'o1@x.com',
      expect.objectContaining({
        subject: 'Your StayNa reports for June 2026',
        attachments: [
          {
            filename: 'revenue-2026-06-01-to-2026-06-30.xlsx',
            content: Buffer.from('revenue-xlsx'),
          },
          {
            filename: 'arrears-aging-2026-07-15.xlsx',
            content: Buffer.from('arrears-xlsx'),
          },
        ],
      }),
    );
    const body = (email.send as jest.Mock).mock.calls[0][1].text as string;
    expect(body).toContain('Hi Maria');
    expect(body).toContain('Revenue report for June 2026');
  });

  it('one failing owner is logged and does not stop the batch', async () => {
    const { cron, reports, email } = buildCron({
      owners: [
        { id: 'o1', email: 'o1@x.com', name: 'Maria' },
        { id: 'o2', email: 'o2@x.com', name: 'Juan' },
      ],
    });
    reports.revenue
      .mockRejectedValueOnce(new Error('db hiccup'))
      .mockResolvedValueOnce({ months: [] });

    await cron.sendMonthlyReports();

    expect(email.send).toHaveBeenCalledTimes(1);
    expect(email.send).toHaveBeenCalledWith(
      'o2@x.com',
      expect.anything(),
    );
  });

  it('no opted-in owners -> completes without sending anything', async () => {
    const { cron, email } = buildCron({ owners: [] });

    await cron.sendMonthlyReports();

    expect(email.send).not.toHaveBeenCalled();
  });
});
