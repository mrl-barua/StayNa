import { NotFoundException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Prisma } from '@prisma/client';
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
  function devicePrisma(existing: { id: string; userId: string } | null) {
    return {
      deviceToken: {
        findUnique: jest.fn().mockResolvedValue(existing),
        deleteMany: jest.fn().mockResolvedValue({ count: existing ? 1 : 0 }),
        upsert: jest.fn().mockResolvedValue({}),
      },
    };
  }

  it('registers a brand-new token without touching any other row', async () => {
    const prisma = devicePrisma(null);
    const svc = await buildService(prisma);

    const result = await svc.registerDevice(USER_ID, 'tok-123', 'android');

    expect(prisma.deviceToken.deleteMany).not.toHaveBeenCalled();
    expect(prisma.deviceToken.upsert).toHaveBeenCalledWith({
      where: { token: 'tok-123' },
      create: { userId: USER_ID, token: 'tok-123', platform: 'android' },
      update: { userId: USER_ID, platform: 'android' },
    });
    expect(result).toEqual({ registered: true });
  });

  it('is idempotent for the same user: re-registering just refreshes the row', async () => {
    const prisma = devicePrisma({ id: 'dt-1', userId: USER_ID });
    const svc = await buildService(prisma);

    const result = await svc.registerDevice(USER_ID, 'tok-123', 'android');

    // Same owner → no handoff delete; the upsert refreshes platform in place.
    expect(prisma.deviceToken.deleteMany).not.toHaveBeenCalled();
    expect(prisma.deviceToken.upsert).toHaveBeenCalledWith({
      where: { token: 'tok-123' },
      create: { userId: USER_ID, token: 'tok-123', platform: 'android' },
      update: { userId: USER_ID, platform: 'android' },
    });
    expect(result).toEqual({ registered: true });
  });

  it("handoff (shared device / hijack attempt): another user's row is DELETED and a fresh one created for the caller", async () => {
    // Covers both the legitimate case (user A logged out, user B logs in on
    // the same device — FCM keeps the token) and the hijack case (a leaked
    // token string): either way the old registration is dropped outright so
    // no stale row keeps routing pushes to the previous owner, and the
    // attacker gains nothing beyond registering the token to *themselves*.
    const prisma = devicePrisma({ id: 'dt-1', userId: 'user-A' });
    const svc = await buildService(prisma);

    const result = await svc.registerDevice(USER_ID, 'tok-123', 'android');

    expect(prisma.deviceToken.deleteMany).toHaveBeenCalledWith({
      where: { token: 'tok-123' },
    });
    // The fresh row is created (upsert lands on its create branch after the
    // delete) for the caller — never a silent cross-user re-point.
    expect(prisma.deviceToken.upsert).toHaveBeenCalledWith({
      where: { token: 'tok-123' },
      create: { userId: USER_ID, token: 'tok-123', platform: 'android' },
      update: { userId: USER_ID, platform: 'android' },
    });
    // The delete strictly precedes the re-create.
    const deleteOrder =
      prisma.deviceToken.deleteMany.mock.invocationCallOrder[0];
    const upsertOrder = prisma.deviceToken.upsert.mock.invocationCallOrder[0];
    expect(deleteOrder).toBeLessThan(upsertOrder);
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
  const row = (id: string) => ({ id, userId: USER_ID });
  // The first `findMany` argument, typed so assertions on take/cursor/where
  // stay safe (the bare mock-call tuple is `any`).
  const firstArg = (findMany: jest.Mock): Prisma.NotificationFindManyArgs => {
    const calls = findMany.mock.calls as Prisma.NotificationFindManyArgs[][];
    return calls[0][0];
  };

  it('defaults to a page size of 20, over-fetching one row to detect more', async () => {
    const findMany = jest.fn().mockResolvedValue([row('a'), row('b')]);
    const svc = await buildService({ notification: { findMany } });

    const result = await svc.list(USER_ID);

    const arg = firstArg(findMany);
    expect(arg.where).toEqual({ userId: USER_ID });
    expect(arg.take).toBe(21); // limit (20) + 1 sentinel
    expect(arg.orderBy).toEqual([{ createdAt: 'desc' }, { id: 'desc' }]);
    expect(arg.skip).toBeUndefined();
    expect(arg.cursor).toBeUndefined();
    // Two rows, fewer than the page size → no further page.
    expect(result.items).toHaveLength(2);
    expect(result.nextCursor).toBeNull();
  });

  it('honors a custom limit and returns nextCursor when more rows exist', async () => {
    // limit 2 → take 3; three rows back means a third page item exists.
    const findMany = jest
      .fn()
      .mockResolvedValue([row('a'), row('b'), row('c')]);
    const svc = await buildService({ notification: { findMany } });

    const result = await svc.list(USER_ID, { limit: 2 });

    expect(firstArg(findMany).take).toBe(3);
    expect(result.items.map((n) => n.id)).toEqual(['a', 'b']);
    expect(result.nextCursor).toBe('b'); // last returned id, not the sentinel
  });

  it('clamps an over-max limit to 100', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ notification: { findMany } });

    await svc.list(USER_ID, { limit: 9999 });

    expect(firstArg(findMany).take).toBe(101); // 100 + 1
  });

  it('advances past a cursor (cursor + skip:1) for the next page', async () => {
    const findMany = jest.fn().mockResolvedValue([row('c'), row('d')]);
    const svc = await buildService({ notification: { findMany } });

    await svc.list(USER_ID, { limit: 2, cursor: 'b' });

    const arg = firstArg(findMany);
    expect(arg.cursor).toEqual({ id: 'b' });
    expect(arg.skip).toBe(1); // skip the cursor row itself
  });

  it('adds readAt:null when unread is set, composing with the pagination', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ notification: { findMany } });

    await svc.list(USER_ID, { unread: true, cursor: 'b' });

    const arg = firstArg(findMany);
    expect(arg.where).toEqual({ userId: USER_ID, readAt: null });
    expect(arg.cursor).toEqual({ id: 'b' });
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
