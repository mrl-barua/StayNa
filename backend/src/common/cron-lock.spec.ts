import { withCronLock } from './cron-lock';
import type { CronLockRunner } from './cron-lock';

/**
 * A prisma stand-in whose $transaction hands the callback a tx client with a
 * scripted pg_try_advisory_xact_lock result.
 */
function makePrisma(locked: boolean) {
  const $queryRaw = jest.fn().mockResolvedValue([{ locked }]);
  const $transaction = jest.fn(
    (
      cb: (tx: { $queryRaw: typeof $queryRaw }) => Promise<unknown>,
      _opts?: unknown,
    ) => cb({ $queryRaw }),
  );
  return {
    prisma: { $transaction } as unknown as CronLockRunner,
    $transaction,
    $queryRaw,
  };
}

describe('withCronLock()', () => {
  it('runs the body and returns true when the try-lock is acquired', async () => {
    const { prisma, $queryRaw } = makePrisma(true);
    const body = jest.fn().mockResolvedValue(undefined);

    await expect(withCronLock(prisma, 'rent-bills', body)).resolves.toBe(true);

    expect(body).toHaveBeenCalledTimes(1);
    // The try variant is used (skip, never block) and it is xact-scoped
    // (auto-release on commit — safe under Prisma's connection pool).
    const sql = ($queryRaw.mock.calls[0][0] as TemplateStringsArray).join('?');
    expect(sql).toContain('pg_try_advisory_xact_lock');
    expect($queryRaw.mock.calls[0][1]).toBe('rent-bills');
  });

  it('skips the body and returns false when another instance holds the lock', async () => {
    const { prisma } = makePrisma(false);
    const body = jest.fn();

    await expect(withCronLock(prisma, 'rent-bills', body)).resolves.toBe(
      false,
    );

    expect(body).not.toHaveBeenCalled();
  });

  it('holds the lock transaction open for the whole body (lock released only after)', async () => {
    const { prisma, $transaction } = makePrisma(true);
    const order: string[] = [];
    const body = jest.fn().mockImplementation(async () => {
      order.push('body');
    });

    await withCronLock(prisma, 'due-date-reminders', body);
    order.push('tx-resolved');

    // The body runs INSIDE the $transaction callback: tx (and so the lock)
    // outlives it.
    expect(order).toEqual(['body', 'tx-resolved']);
    // Long-cron headroom: a custom timeout must be passed (Prisma's 5s
    // default would kill a slow run and release the lock mid-flight).
    const opts = $transaction.mock.calls[0][1] as { timeout?: number };
    expect(opts.timeout).toBeGreaterThan(5000);
  });

  it('propagates body errors (the run fails loudly, the tx lock still releases)', async () => {
    const { prisma } = makePrisma(true);
    const boom = new Error('cron body failed');
    const body = jest.fn().mockRejectedValue(boom);

    await expect(withCronLock(prisma, 'maintenance', body)).rejects.toThrow(
      boom,
    );
  });
});
