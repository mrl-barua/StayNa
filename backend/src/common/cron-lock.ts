import { Logger } from '@nestjs/common';
import { Prisma } from '@prisma/client';

/**
 * How long a cron may hold the lock's transaction. Generous ceiling — the
 * heaviest cron (rent generation) is O(tenancies) with small writes and
 * finishes in seconds even at scale; the ceiling only bounds a hung run.
 */
const LOCK_TX_TIMEOUT_MS = 10 * 60 * 1000;
/** How long to wait for a pool connection before giving up the run. */
const LOCK_TX_MAX_WAIT_MS = 10 * 1000;

/** The `$transaction` overload this helper needs (satisfied by PrismaService). */
export interface CronLockRunner {
  $transaction<T>(
    fn: (tx: Prisma.TransactionClient) => Promise<T>,
    options?: { maxWait?: number; timeout?: number },
  ): Promise<T>;
}

const logger = new Logger('CronLock');

/**
 * Runs `fn` under a Postgres advisory lock so at most one API instance
 * executes a given cron at a time — the "exactly one instance" note in
 * docker-compose.prod.yml enforced in code instead of by comment.
 *
 * Uses the TRY + transaction-scoped variant (`pg_try_advisory_xact_lock`):
 * a second instance skips immediately instead of queueing a duplicate run,
 * and the lock releases automatically when the wrapping transaction ends —
 * no unlock call to lose to a crash or to Prisma's connection pooling
 * (session-level advisory locks are per-connection and would leak under a
 * pool). The transaction stays open (holding the lock) for the duration of
 * `fn`; `fn` itself keeps using the regular prisma client, identical to the
 * unlocked behavior on a single instance.
 *
 * Returns true when `fn` ran, false when another holder made this a no-op.
 */
export async function withCronLock(
  prisma: CronLockRunner,
  lockName: string,
  fn: () => Promise<void>,
): Promise<boolean> {
  return prisma.$transaction(
    async (tx) => {
      // hashtext() folds the name to the int key advisory locks expect.
      const [{ locked }] = await tx.$queryRaw<[{ locked: boolean }]>`
        SELECT pg_try_advisory_xact_lock(hashtext(${lockName})) AS locked
      `;
      if (!locked) {
        logger.log(`Skipping "${lockName}" — another instance holds the lock`);
        return false;
      }
      await fn();
      return true;
    },
    { maxWait: LOCK_TX_MAX_WAIT_MS, timeout: LOCK_TX_TIMEOUT_MS },
  );
}
