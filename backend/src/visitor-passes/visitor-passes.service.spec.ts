import {
  BadRequestException,
  ConflictException,
  NotFoundException,
} from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { VisitorPassStatus } from '@prisma/client';
import { manilaToday } from '../bills/manila-date';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { VisitorPassesService } from './visitor-passes.service';

const USER_ID = 'user-uuid';
const OWNER_ID = 'owner-uuid';
const TENANCY_ID = 'tenancy-uuid';
const PASS_ID = 'pass-uuid';

function tomorrow(): string {
  const t = manilaToday();
  return new Date(t.getTime() + 86_400_000).toISOString().slice(0, 10);
}

function makePrisma(overrides: Record<string, unknown> = {}) {
  const prisma = {
    tenancy: { findFirst: jest.fn() },
    visitorPass: {
      create: jest.fn().mockResolvedValue({ id: PASS_ID }),
      findMany: jest.fn().mockResolvedValue([]),
      findFirst: jest.fn(),
      findUniqueOrThrow: jest.fn().mockResolvedValue({ id: PASS_ID }),
      updateMany: jest.fn().mockResolvedValue({ count: 1 }),
    },
    ...overrides,
  };
  return prisma;
}

async function buildService(
  prisma: object,
  notifications: object = { create: jest.fn().mockResolvedValue({}) },
): Promise<VisitorPassesService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      VisitorPassesService,
      { provide: PrismaService, useValue: prisma },
      { provide: NotificationsService, useValue: notifications },
    ],
  }).compile();
  return module.get(VisitorPassesService);
}

describe('VisitorPassesService.create()', () => {
  it('no active tenancy -> ConflictException, nothing written', async () => {
    const prisma = makePrisma();
    (prisma.tenancy.findFirst as jest.Mock).mockResolvedValue(null);
    const svc = await buildService(prisma);

    await expect(
      svc.create(USER_ID, {
        visitorName: 'Maria',
        visitDate: tomorrow(),
        durationDays: 1,
      }),
    ).rejects.toThrow(ConflictException);
    expect(prisma.visitorPass.create).not.toHaveBeenCalled();
  });

  it('a past visitDate -> BadRequestException', async () => {
    const prisma = makePrisma();
    (prisma.tenancy.findFirst as jest.Mock).mockResolvedValue({
      id: TENANCY_ID,
      tenantName: 'Juan',
      room: { house: { ownerId: OWNER_ID } },
    });
    const svc = await buildService(prisma);

    await expect(
      svc.create(USER_ID, {
        visitorName: 'Maria',
        visitDate: '2020-01-01',
        durationDays: 1,
      }),
    ).rejects.toThrow(BadRequestException);
    expect(prisma.visitorPass.create).not.toHaveBeenCalled();
  });

  it('creates the pass under the active tenancy and notifies the owner', async () => {
    const prisma = makePrisma();
    const notifications = { create: jest.fn().mockResolvedValue({}) };
    (prisma.tenancy.findFirst as jest.Mock).mockResolvedValue({
      id: TENANCY_ID,
      tenantName: 'Juan',
      room: { house: { ownerId: OWNER_ID } },
    });
    const svc = await buildService(prisma, notifications);
    const visitDate = tomorrow();

    await svc.create(USER_ID, {
      visitorName: 'Maria',
      visitDate,
      durationDays: 2,
      note: 'Sister visiting',
    });

    const createArg = (prisma.visitorPass.create as jest.Mock).mock
      .calls[0][0] as { data: Record<string, unknown> };
    expect(createArg.data.tenancyId).toBe(TENANCY_ID);
    expect(createArg.data.visitorName).toBe('Maria');
    expect(createArg.data.durationDays).toBe(2);
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: OWNER_ID,
        type: NotificationType.VISITOR_PASS_REQUESTED,
      }),
    );
  });

  it('accepts a visitDate of exactly today', async () => {
    const prisma = makePrisma();
    (prisma.tenancy.findFirst as jest.Mock).mockResolvedValue({
      id: TENANCY_ID,
      tenantName: 'Juan',
      room: { house: { ownerId: OWNER_ID } },
    });
    const svc = await buildService(prisma);
    const today = manilaToday().toISOString().slice(0, 10);

    await expect(
      svc.create(USER_ID, {
        visitorName: 'Maria',
        visitDate: today,
        durationDays: 1,
      }),
    ).resolves.toBeDefined();
  });
});

describe('VisitorPassesService.listForTenant()', () => {
  it('scopes to the caller and composes an optional status filter', async () => {
    const prisma = makePrisma();
    const svc = await buildService(prisma);

    await svc.listForTenant(USER_ID, { status: VisitorPassStatus.PENDING });

    const arg = (prisma.visitorPass.findMany as jest.Mock).mock
      .calls[0][0] as { where: Record<string, unknown> };
    expect(arg.where).toEqual({
      tenancy: { userId: USER_ID },
      status: VisitorPassStatus.PENDING,
    });
  });
});

describe('VisitorPassesService.listForOwner()', () => {
  it("scopes to the owner's houses and composes optional houseId/status filters", async () => {
    const prisma = makePrisma();
    const svc = await buildService(prisma);

    await svc.listForOwner(OWNER_ID, { houseId: 'house-1' });

    const arg = (prisma.visitorPass.findMany as jest.Mock).mock
      .calls[0][0] as { where: { tenancy: Record<string, unknown> } };
    expect(arg.where.tenancy).toEqual({
      room: { houseId: 'house-1', house: { ownerId: OWNER_ID } },
    });
  });
});

describe('VisitorPassesService.cancel()', () => {
  it('not found (cross-tenant IDOR) -> NotFoundException', async () => {
    const prisma = makePrisma();
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue(null);
    const svc = await buildService(prisma);

    await expect(svc.cancel(USER_ID, PASS_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('already decided -> ConflictException', async () => {
    const prisma = makePrisma();
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue({
      id: PASS_ID,
      status: VisitorPassStatus.APPROVED,
    });
    const svc = await buildService(prisma);

    await expect(svc.cancel(USER_ID, PASS_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(prisma.visitorPass.updateMany).not.toHaveBeenCalled();
  });

  it('cancels a still-pending pass', async () => {
    const prisma = makePrisma();
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue({
      id: PASS_ID,
      status: VisitorPassStatus.PENDING,
    });
    const svc = await buildService(prisma);

    await svc.cancel(USER_ID, PASS_ID);

    expect(prisma.visitorPass.updateMany).toHaveBeenCalledWith({
      where: { id: PASS_ID, status: VisitorPassStatus.PENDING },
      data: { status: VisitorPassStatus.CANCELLED },
    });
  });

  it('a concurrent decision (updateMany count 0) -> ConflictException', async () => {
    const prisma = makePrisma();
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue({
      id: PASS_ID,
      status: VisitorPassStatus.PENDING,
    });
    (prisma.visitorPass.updateMany as jest.Mock).mockResolvedValue({
      count: 0,
    });
    const svc = await buildService(prisma);

    await expect(svc.cancel(USER_ID, PASS_ID)).rejects.toThrow(
      ConflictException,
    );
  });
});

describe('VisitorPassesService.approve()', () => {
  it("someone else's pass -> NotFoundException (IDOR)", async () => {
    const prisma = makePrisma();
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue(null);
    const svc = await buildService(prisma);

    await expect(svc.approve(OWNER_ID, PASS_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('already decided -> ConflictException, no transition attempted', async () => {
    const prisma = makePrisma();
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue({
      id: PASS_ID,
      status: VisitorPassStatus.DENIED,
      visitorName: 'Maria',
      visitDate: new Date('2026-07-05'),
      tenancy: { userId: USER_ID },
    });
    const svc = await buildService(prisma);

    await expect(svc.approve(OWNER_ID, PASS_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(prisma.visitorPass.updateMany).not.toHaveBeenCalled();
  });

  it('approves a pending pass and notifies the tenant after the transition', async () => {
    const prisma = makePrisma();
    const notifications = { create: jest.fn().mockResolvedValue({}) };
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue({
      id: PASS_ID,
      status: VisitorPassStatus.PENDING,
      visitorName: 'Maria',
      visitDate: new Date('2026-07-05'),
      tenancy: { userId: USER_ID },
    });
    const svc = await buildService(prisma, notifications);

    await svc.approve(OWNER_ID, PASS_ID);

    expect(prisma.visitorPass.updateMany).toHaveBeenCalledWith({
      where: { id: PASS_ID, status: VisitorPassStatus.PENDING },
      data: expect.objectContaining({ status: VisitorPassStatus.APPROVED }),
    });
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: USER_ID,
        type: NotificationType.VISITOR_PASS_DECIDED,
        title: 'Visitor pass approved',
      }),
    );
  });

  it('a race that loses to a concurrent decision -> ConflictException, tenant not notified', async () => {
    const prisma = makePrisma();
    const notifications = { create: jest.fn() };
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue({
      id: PASS_ID,
      status: VisitorPassStatus.PENDING,
      visitorName: 'Maria',
      visitDate: new Date('2026-07-05'),
      tenancy: { userId: USER_ID },
    });
    (prisma.visitorPass.updateMany as jest.Mock).mockResolvedValue({
      count: 0,
    });
    const svc = await buildService(prisma, notifications);

    await expect(svc.approve(OWNER_ID, PASS_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(notifications.create).not.toHaveBeenCalled();
  });

  it('an unregistered tenant (no userId) is silently skipped, not notified', async () => {
    const prisma = makePrisma();
    const notifications = { create: jest.fn() };
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue({
      id: PASS_ID,
      status: VisitorPassStatus.PENDING,
      visitorName: 'Maria',
      visitDate: new Date('2026-07-05'),
      tenancy: { userId: null },
    });
    const svc = await buildService(prisma, notifications);

    await svc.approve(OWNER_ID, PASS_ID);

    expect(notifications.create).not.toHaveBeenCalled();
  });
});

describe('VisitorPassesService.deny()', () => {
  it('denies a pending pass with a reason and includes it in the tenant notification', async () => {
    const prisma = makePrisma();
    const notifications = { create: jest.fn().mockResolvedValue({}) };
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue({
      id: PASS_ID,
      status: VisitorPassStatus.PENDING,
      visitorName: 'Maria',
      visitDate: new Date('2026-07-05'),
      tenancy: { userId: USER_ID },
    });
    const svc = await buildService(prisma, notifications);

    await svc.deny(OWNER_ID, PASS_ID, { decisionNote: 'No visitors today' });

    expect(prisma.visitorPass.updateMany).toHaveBeenCalledWith({
      where: { id: PASS_ID, status: VisitorPassStatus.PENDING },
      data: expect.objectContaining({
        status: VisitorPassStatus.DENIED,
        decisionNote: 'No visitors today',
      }),
    });
    const notifyArg = notifications.create.mock.calls[0][0] as {
      body: string;
    };
    expect(notifyArg.body).toContain('No visitors today');
  });

  it('denies without a note -> no reason suffix in the notification body', async () => {
    const prisma = makePrisma();
    const notifications = { create: jest.fn().mockResolvedValue({}) };
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue({
      id: PASS_ID,
      status: VisitorPassStatus.PENDING,
      visitorName: 'Maria',
      visitDate: new Date('2026-07-05'),
      tenancy: { userId: USER_ID },
    });
    const svc = await buildService(prisma, notifications);

    await svc.deny(OWNER_ID, PASS_ID, {});

    const notifyArg = notifications.create.mock.calls[0][0] as {
      body: string;
    };
    expect(notifyArg.body.endsWith('was denied')).toBe(true);
  });

  it('already decided -> ConflictException', async () => {
    const prisma = makePrisma();
    (prisma.visitorPass.findFirst as jest.Mock).mockResolvedValue({
      id: PASS_ID,
      status: VisitorPassStatus.CANCELLED,
    });
    const svc = await buildService(prisma);

    await expect(svc.deny(OWNER_ID, PASS_ID, {})).rejects.toThrow(
      ConflictException,
    );
  });
});
