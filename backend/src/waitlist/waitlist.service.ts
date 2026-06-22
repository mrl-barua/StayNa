import { Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { CreateWaitlistLeadDto } from './dto/waitlist.dto';

@Injectable()
export class WaitlistService {
  constructor(private readonly prisma: PrismaService) {}

  /**
   * Persist a waitlist lead, deduped by email. A re-submission refreshes the
   * lead's details (and `updatedAt`) instead of creating a duplicate row, so
   * there is always exactly one row per email address.
   */
  async submit(dto: CreateWaitlistLeadDto): Promise<{ ok: true }> {
    const { name, email, houses, message } = dto;
    try {
      await this.prisma.waitlistLead.upsert({
        where: { email },
        create: { name, email, houses, message },
        update: { name, houses, message },
      });
    } catch (err) {
      // Two concurrent first-time submissions for the same new email can race
      // the upsert's INSERT; the loser hits the unique constraint (P2002). The
      // row exists either way, so the submission still succeeded — stay
      // idempotent and swallow only that case; surface every other error.
      if (
        err instanceof Prisma.PrismaClientKnownRequestError &&
        err.code === 'P2002'
      ) {
        return { ok: true };
      }
      throw err;
    }
    return { ok: true };
  }
}
