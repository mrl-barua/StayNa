import { ConflictException } from '@nestjs/common';
import { Prisma } from '@prisma/client';

/** The one `$transaction` overload this helper needs (satisfied by PrismaService). */
interface TransactionRunner {
  $transaction<T>(
    fn: (tx: Prisma.TransactionClient) => Promise<T>,
    options?: { isolationLevel?: Prisma.TransactionIsolationLevel },
  ): Promise<T>;
}

/**
 * Runs `fn` in a SERIALIZABLE interactive transaction so check-then-write
 * sequences (e.g. "count occupants, then create") cannot both pass under
 * concurrency. Postgres aborts one loser with a serialization failure
 * (Prisma P2034); that loser is retried once — if it loses again, the caller
 * gets a 409 with `conflictMessage` instead of a raw 500.
 */
export async function runSerializable<T>(
  prisma: TransactionRunner,
  fn: (tx: Prisma.TransactionClient) => Promise<T>,
  conflictMessage: string,
): Promise<T> {
  for (let attempt = 0; ; attempt++) {
    try {
      return await prisma.$transaction(fn, {
        isolationLevel: Prisma.TransactionIsolationLevel.Serializable,
      });
    } catch (e) {
      const isSerializationFailure =
        e instanceof Prisma.PrismaClientKnownRequestError && e.code === 'P2034';
      if (!isSerializationFailure) throw e;
      if (attempt >= 1) throw new ConflictException(conflictMessage);
      // else: retry once
    }
  }
}
