import { Test, TestingModule } from '@nestjs/testing';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { CreateWaitlistLeadDto } from './dto/waitlist.dto';
import { WaitlistService } from './waitlist.service';

const LEAD: CreateWaitlistLeadDto = {
  name: 'Maria Santos',
  email: 'maria@example.com',
  houses: 'Sunrise Boarding House',
  message: 'Two buildings, ~12 rooms.',
};

async function buildService(upsert: jest.Mock): Promise<WaitlistService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      WaitlistService,
      { provide: PrismaService, useValue: { waitlistLead: { upsert } } },
    ],
  }).compile();
  return module.get<WaitlistService>(WaitlistService);
}

describe('WaitlistService.submit()', () => {
  it('upserts a new lead by email and returns { ok: true }', async () => {
    const upsert = jest.fn().mockResolvedValue({ id: 'lead-1' });
    const svc = await buildService(upsert);

    await expect(svc.submit(LEAD)).resolves.toEqual({ ok: true });

    expect(upsert).toHaveBeenCalledTimes(1);
    expect(upsert).toHaveBeenCalledWith({
      where: { email: LEAD.email },
      create: {
        name: LEAD.name,
        email: LEAD.email,
        houses: LEAD.houses,
        message: LEAD.message,
      },
      update: {
        name: LEAD.name,
        houses: LEAD.houses,
        message: LEAD.message,
      },
    });
  });

  it('deduplicates by email: two submissions both key the same email and only refresh', async () => {
    const upsert = jest.fn().mockResolvedValue({ id: 'lead-1' });
    const svc = await buildService(upsert);

    await expect(svc.submit(LEAD)).resolves.toEqual({ ok: true });
    const updated: CreateWaitlistLeadDto = {
      ...LEAD,
      houses: 'Sunrise + Mabini Annex',
      message: 'Now three buildings.',
    };
    await expect(svc.submit(updated)).resolves.toEqual({ ok: true });

    // Two distinct submissions → two upserts, both keyed on the same email, and
    // neither `update` carries `email`, so the second can only refresh the one
    // existing row (never insert a duplicate).
    expect(upsert).toHaveBeenCalledTimes(2);
    for (const [arg] of upsert.mock.calls as Array<
      [{ where: { email: string }; update: Record<string, unknown> }]
    >) {
      expect(arg.where).toEqual({ email: LEAD.email });
      expect(arg.update).not.toHaveProperty('email');
    }
    const second = upsert.mock.calls[1][0] as {
      update: Record<string, unknown>;
    };
    expect(second.update).toEqual({
      name: updated.name,
      houses: updated.houses,
      message: updated.message,
    });
  });

  it('stays idempotent when a concurrent first submit wins the unique race (P2002)', async () => {
    const p2002 = new Prisma.PrismaClientKnownRequestError(
      'Unique constraint failed on the fields: (`email`)',
      { code: 'P2002', clientVersion: 'test' },
    );
    const upsert = jest.fn().mockRejectedValue(p2002);
    const svc = await buildService(upsert);

    // The row exists (the racing winner created it) → the submission succeeded.
    await expect(svc.submit(LEAD)).resolves.toEqual({ ok: true });
    expect(upsert).toHaveBeenCalledTimes(1);
  });

  it('rethrows non-P2002 database errors', async () => {
    const upsert = jest.fn().mockRejectedValue(new Error('connection lost'));
    const svc = await buildService(upsert);

    await expect(svc.submit(LEAD)).rejects.toThrow('connection lost');
  });

  it('forwards an optional, omitted message as undefined', async () => {
    const upsert = jest.fn().mockResolvedValue({ id: 'lead-2' });
    const svc = await buildService(upsert);

    const noMessage: CreateWaitlistLeadDto = {
      name: 'Jose Rizal',
      email: 'jose@example.com',
      houses: 'Calamba House',
    };
    await svc.submit(noMessage);

    expect(upsert).toHaveBeenCalledWith({
      where: { email: noMessage.email },
      create: {
        name: noMessage.name,
        email: noMessage.email,
        houses: noMessage.houses,
        message: undefined,
      },
      update: {
        name: noMessage.name,
        houses: noMessage.houses,
        message: undefined,
      },
    });
  });
});
