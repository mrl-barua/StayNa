import { Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { CreateWaitlistLeadDto } from './dto/waitlist.dto';

@Injectable()
export class WaitlistService {
  constructor(private readonly prisma: PrismaService) {}

  /**
   * Persist a waitlist lead, create-if-absent by email. This is a public,
   * unauthenticated endpoint, so a re-submission for an existing email
   * succeeds WITHOUT touching the stored row — anyone knowing an email must
   * be able neither to overwrite that lead's details nor to learn whether it
   * exists (the response is identical either way).
   */
  async submit(dto: CreateWaitlistLeadDto): Promise<{ ok: true }> {
    const { name, email, houses, message } = dto;
    try {
      await this.prisma.waitlistLead.create({
        data: { name, email, houses, message },
      });
    } catch (err) {
      // Email already on the list (also covers two concurrent first-time
      // submissions racing the INSERT) — idempotent success, stored lead
      // untouched. Surface every other error.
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
