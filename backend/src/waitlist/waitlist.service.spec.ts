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

const p2002 = () =>
  new Prisma.PrismaClientKnownRequestError(
    'Unique constraint failed on the fields: (`email`)',
    { code: 'P2002', clientVersion: 'test' },
  );

async function buildService(create: jest.Mock): Promise<WaitlistService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      WaitlistService,
      // create-if-absent: the service must only ever INSERT — deliberately no
      // update/upsert on the mock, so any overwrite attempt explodes loudly.
      { provide: PrismaService, useValue: { waitlistLead: { create } } },
    ],
  }).compile();
  return module.get<WaitlistService>(WaitlistService);
}

describe('WaitlistService.submit()', () => {
  it('creates a new lead and returns { ok: true }', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'lead-1' });
    const svc = await buildService(create);

    await expect(svc.submit(LEAD)).resolves.toEqual({ ok: true });

    expect(create).toHaveBeenCalledTimes(1);
    expect(create).toHaveBeenCalledWith({
      data: {
        name: LEAD.name,
        email: LEAD.email,
        houses: LEAD.houses,
        message: LEAD.message,
      },
    });
  });

  it('existing email: succeeds WITHOUT touching the stored lead (no overwrite, no oracle)', async () => {
    // First submit created the row; the re-submission's INSERT hits the email
    // unique constraint. The response is indistinguishable from a fresh
    // create, and no update ever runs — anyone knowing an email can neither
    // rewrite that lead's details nor learn it exists.
    const create = jest
      .fn()
      .mockResolvedValueOnce({ id: 'lead-1' })
      .mockRejectedValueOnce(p2002());
    const svc = await buildService(create);

    await expect(svc.submit(LEAD)).resolves.toEqual({ ok: true });
    const hijack: CreateWaitlistLeadDto = {
      ...LEAD,
      name: 'Overwritten Name',
      houses: 'Someone else entirely',
    };
    await expect(svc.submit(hijack)).resolves.toEqual({ ok: true });

    // Both attempts were pure INSERTs (the second failed silently) — the mock
    // exposes no update/upsert, so the stored lead cannot have been modified.
    expect(create).toHaveBeenCalledTimes(2);
  });

  it('stays idempotent when a concurrent first submit wins the unique race (P2002)', async () => {
    const create = jest.fn().mockRejectedValue(p2002());
    const svc = await buildService(create);

    // The row exists (the racing winner created it) → the submission succeeded.
    await expect(svc.submit(LEAD)).resolves.toEqual({ ok: true });
    expect(create).toHaveBeenCalledTimes(1);
  });

  it('rethrows non-P2002 database errors', async () => {
    const create = jest.fn().mockRejectedValue(new Error('connection lost'));
    const svc = await buildService(create);

    await expect(svc.submit(LEAD)).rejects.toThrow('connection lost');
  });

  it('forwards an optional, omitted message as undefined', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'lead-2' });
    const svc = await buildService(create);

    const noMessage: CreateWaitlistLeadDto = {
      name: 'Jose Rizal',
      email: 'jose@example.com',
      houses: 'Calamba House',
    };
    await svc.submit(noMessage);

    expect(create).toHaveBeenCalledWith({
      data: {
        name: noMessage.name,
        email: noMessage.email,
        houses: noMessage.houses,
        message: undefined,
      },
    });
  });
});
