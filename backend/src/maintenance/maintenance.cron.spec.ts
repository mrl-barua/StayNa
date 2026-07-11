import {
  DEVICE_TOKEN_STALE_DAYS,
  INVITE_CODE_GRACE_DAYS,
  MaintenanceCron,
  ONE_TIME_CODE_RETENTION_DAYS,
  READ_NOTIFICATION_RETENTION_DAYS,
} from './maintenance.cron';

const DAY_MS = 24 * 60 * 60 * 1000;

function buildCron(opts: { lockAcquired?: boolean } = {}) {
  const lockQueryRaw = jest
    .fn()
    .mockResolvedValue([{ locked: opts.lockAcquired ?? true }]);
  const prisma = {
    $transaction: jest.fn(
      (cb: (tx: { $queryRaw: jest.Mock }) => Promise<unknown>) =>
        cb({ $queryRaw: lockQueryRaw }),
    ),
    refreshToken: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
    inviteCode: { deleteMany: jest.fn().mockResolvedValue({ count: 2 }) },
    notification: { deleteMany: jest.fn().mockResolvedValue({ count: 3 }) },
    deviceToken: { deleteMany: jest.fn().mockResolvedValue({ count: 4 }) },
    passwordResetCode: { deleteMany: jest.fn().mockResolvedValue({ count: 5 }) },
    emailVerificationCode: {
      deleteMany: jest.fn().mockResolvedValue({ count: 6 }),
    },
    // Auto-downgrade step: no cancelled/lapsed owners by default in these specs.
    user: { findMany: jest.fn().mockResolvedValue([]) },
  };
  const subscription = { autoDowngradeOwner: jest.fn().mockResolvedValue({}) };
  const cron = new MaintenanceCron(prisma as any, subscription as any);
  return { cron, prisma, subscription };
}

const whereOf = (fn: jest.Mock) =>
  (fn.mock.calls[0][0] as { where: Record<string, any> }).where;

/** The delete cutoff must sit `days` back from now (± a test-runtime margin). */
function expectDaysAgo(cutoff: Date, days: number) {
  expect(Math.abs(Date.now() - days * DAY_MS - cutoff.getTime())).toBeLessThan(
    5000,
  );
}

describe('MaintenanceCron.cleanup()', () => {
  it('advisory lock held elsewhere → deletes nothing', async () => {
    const { cron, prisma } = buildCron({ lockAcquired: false });

    await cron.cleanup();

    expect(prisma.refreshToken.deleteMany).not.toHaveBeenCalled();
    expect(prisma.inviteCode.deleteMany).not.toHaveBeenCalled();
    expect(prisma.notification.deleteMany).not.toHaveBeenCalled();
    expect(prisma.deviceToken.deleteMany).not.toHaveBeenCalled();
    expect(prisma.passwordResetCode.deleteMany).not.toHaveBeenCalled();
    expect(prisma.emailVerificationCode.deleteMany).not.toHaveBeenCalled();
  });

  it('deletes refresh tokens strictly past their expiry (no grace needed)', async () => {
    const { cron, prisma } = buildCron();

    await cron.cleanup();

    const where = whereOf(prisma.refreshToken.deleteMany);
    expect(where.expiresAt.lt).toBeInstanceOf(Date);
    expectDaysAgo(where.expiresAt.lt as Date, 0); // "now"
  });

  it('deletes invite codes only past the grace period: used OR (unused AND expired)', async () => {
    const { cron, prisma } = buildCron();

    await cron.cleanup();

    const where = whereOf(prisma.inviteCode.deleteMany);
    const [usedClause, expiredClause] = where.OR as [
      { usedAt: { lt: Date } },
      { usedAt: null; expiresAt: { lt: Date } },
    ];
    expectDaysAgo(usedClause.usedAt.lt, INVITE_CODE_GRACE_DAYS);
    // The unused branch MUST pin usedAt: null — otherwise a used-yesterday
    // code whose expiry passed a month ago would be deleted early.
    expect(expiredClause.usedAt).toBeNull();
    expectDaysAgo(expiredClause.expiresAt.lt, INVITE_CODE_GRACE_DAYS);
  });

  it('deletes only READ notifications older than the retention window', async () => {
    const { cron, prisma } = buildCron();

    await cron.cleanup();

    const where = whereOf(prisma.notification.deleteMany);
    // readAt: { lt } can never match readAt: null — unread rows are safe.
    expectDaysAgo(where.readAt.lt as Date, READ_NOTIFICATION_RETENTION_DAYS);
    expect(Object.keys(where)).toEqual(['readAt']);
  });

  it('deletes device tokens not re-registered within the stale window', async () => {
    const { cron, prisma } = buildCron();

    await cron.cleanup();

    const where = whereOf(prisma.deviceToken.deleteMany);
    expectDaysAgo(where.updatedAt.lt as Date, DEVICE_TOKEN_STALE_DAYS);
  });

  it('purges one-time codes (reset + verification) a day past their expiry', async () => {
    const { cron, prisma } = buildCron();

    await cron.cleanup();

    for (const fn of [
      prisma.passwordResetCode.deleteMany,
      prisma.emailVerificationCode.deleteMany,
    ]) {
      const where = whereOf(fn);
      // expiresAt-keyed: covers used AND expired-unused rows (usedAt always
      // precedes expiry) while a still-live code can never match.
      expectDaysAgo(where.expiresAt.lt as Date, ONE_TIME_CODE_RETENTION_DAYS);
      expect(Object.keys(where)).toEqual(['expiresAt']);
    }
  });
});
