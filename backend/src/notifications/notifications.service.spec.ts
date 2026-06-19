import { NotFoundException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { PrismaService } from '../prisma/prisma.service';
import { NotificationDeliveryService } from './notification-delivery.service';
import { NotificationType } from './notification-types';
import { NotificationsService } from './notifications.service';

const USER_ID = 'user-uuid';
const NOTIF_ID = 'notif-uuid';

const delivery = { dispatch: jest.fn() };

beforeEach(() => delivery.dispatch.mockReset());

async function buildService(
  prismaMock: object,
): Promise<NotificationsService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      NotificationsService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: NotificationDeliveryService, useValue: delivery },
    ],
  }).compile();
  return module.get<NotificationsService>(NotificationsService);
}

describe('NotificationsService.create()', () => {
  it('persists the row, dispatches it best-effort and returns it', async () => {
    const row = { id: NOTIF_ID, userId: USER_ID, type: 'TICKET_CREATED' };
    const prisma = {
      notification: { create: jest.fn().mockResolvedValue(row) },
    };
    const svc = await buildService(prisma);

    const result = await svc.create({
      userId: USER_ID,
      type: NotificationType.TICKET_CREATED,
      title: 'New ticket',
      body: 'A tenant filed a ticket',
      payload: { ticketId: 't1' },
    });

    const createArg = prisma.notification.create.mock.calls[0][0];
    expect(createArg.data).toMatchObject({
      userId: USER_ID,
      type: 'TICKET_CREATED',
      title: 'New ticket',
      body: 'A tenant filed a ticket',
      payload: { ticketId: 't1' },
    });
    // Fan-out is invoked with the persisted row.
    expect(delivery.dispatch).toHaveBeenCalledWith(row);
    expect(result).toBe(row);
  });
});

describe('NotificationsService.registerDevice()', () => {
  it('upserts the device token to the current user', async () => {
    const prisma = {
      deviceToken: { upsert: jest.fn().mockResolvedValue({}) },
    };
    const svc = await buildService(prisma);

    const result = await svc.registerDevice(USER_ID, 'tok-123', 'android');

    expect(prisma.deviceToken.upsert).toHaveBeenCalledWith({
      where: { token: 'tok-123' },
      create: { userId: USER_ID, token: 'tok-123', platform: 'android' },
      update: { userId: USER_ID, platform: 'android' },
    });
    expect(result).toEqual({ registered: true });
  });
});

describe('NotificationsService.unregisterDevice()', () => {
  it('deletes the token scoped to the user', async () => {
    const prisma = {
      deviceToken: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
    };
    const svc = await buildService(prisma);

    const result = await svc.unregisterDevice(USER_ID, 'tok-123');

    expect(prisma.deviceToken.deleteMany).toHaveBeenCalledWith({
      where: { token: 'tok-123', userId: USER_ID },
    });
    expect(result).toEqual({ unregistered: true });
  });
});

describe('NotificationsService.list()', () => {
  it('lists newest-first, capped at 100, no read filter by default', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ notification: { findMany } });

    await svc.list(USER_ID);

    expect(findMany).toHaveBeenCalledWith({
      where: { userId: USER_ID },
      orderBy: { createdAt: 'desc' },
      take: 100,
    });
  });

  it('adds readAt:null when unreadOnly is set', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ notification: { findMany } });

    await svc.list(USER_ID, true);

    expect(findMany.mock.calls[0][0].where).toEqual({
      userId: USER_ID,
      readAt: null,
    });
  });
});

describe('NotificationsService.unreadCount()', () => {
  it('counts unread notifications for the user', async () => {
    const count = jest.fn().mockResolvedValue(3);
    const svc = await buildService({ notification: { count } });

    const result = await svc.unreadCount(USER_ID);

    expect(count).toHaveBeenCalledWith({
      where: { userId: USER_ID, readAt: null },
    });
    expect(result).toEqual({ count: 3 });
  });
});

describe('NotificationsService.markRead()', () => {
  it('throws NotFound for a missing notification', async () => {
    const prisma = {
      notification: {
        findFirst: jest.fn().mockResolvedValue(null),
        update: jest.fn(),
      },
    };
    const svc = await buildService(prisma);

    await expect(svc.markRead(USER_ID, NOTIF_ID)).rejects.toThrow(
      NotFoundException,
    );
    expect(prisma.notification.update).not.toHaveBeenCalled();
  });

  it('preserves the first read time when already read', async () => {
    const readAt = new Date('2026-01-01T00:00:00.000Z');
    const prisma = {
      notification: {
        findFirst: jest.fn().mockResolvedValue({ id: NOTIF_ID, readAt }),
        update: jest.fn().mockResolvedValue({}),
      },
    };
    const svc = await buildService(prisma);

    await svc.markRead(USER_ID, NOTIF_ID);

    expect(prisma.notification.update).toHaveBeenCalledWith({
      where: { id: NOTIF_ID },
      data: { readAt },
    });
  });

  it('sets a fresh read time when previously unread', async () => {
    const prisma = {
      notification: {
        findFirst: jest.fn().mockResolvedValue({ id: NOTIF_ID, readAt: null }),
        update: jest.fn().mockResolvedValue({}),
      },
    };
    const svc = await buildService(prisma);

    await svc.markRead(USER_ID, NOTIF_ID);

    const arg = prisma.notification.update.mock.calls[0][0];
    expect(arg.data.readAt).toBeInstanceOf(Date);
  });
});

describe('NotificationsService.markAllRead()', () => {
  it('marks all unread read and returns the count', async () => {
    const updateMany = jest.fn().mockResolvedValue({ count: 5 });
    const svc = await buildService({ notification: { updateMany } });

    const result = await svc.markAllRead(USER_ID);

    const arg = updateMany.mock.calls[0][0];
    expect(arg.where).toEqual({ userId: USER_ID, readAt: null });
    expect(arg.data.readAt).toBeInstanceOf(Date);
    expect(result).toEqual({ updated: 5 });
  });
});

describe('NotificationsService.remove()', () => {
  it('throws NotFound when nothing was deleted', async () => {
    const prisma = {
      notification: {
        deleteMany: jest.fn().mockResolvedValue({ count: 0 }),
      },
    };
    const svc = await buildService(prisma);

    await expect(svc.remove(USER_ID, NOTIF_ID)).rejects.toThrow(
      NotFoundException,
    );
  });

  it('returns deleted:true when a row was removed', async () => {
    const prisma = {
      notification: {
        deleteMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
    };
    const svc = await buildService(prisma);

    const result = await svc.remove(USER_ID, NOTIF_ID);

    expect(prisma.notification.deleteMany).toHaveBeenCalledWith({
      where: { id: NOTIF_ID, userId: USER_ID },
    });
    expect(result).toEqual({ deleted: true });
  });
});
