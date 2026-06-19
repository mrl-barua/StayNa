import { Logger } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Notification } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { EmailDriver } from './delivery/email.driver';
import { PushDriver } from './delivery/push.driver';
import { NotificationDeliveryService } from './notification-delivery.service';

const USER_ID = 'user-uuid';

const notification = (over: Partial<Notification> = {}): Notification =>
  ({
    id: 'notif-uuid',
    userId: USER_ID,
    type: 'TICKET_CREATED',
    title: 'New ticket',
    body: 'A tenant filed a ticket',
    payload: { ticketId: 't1' },
    readAt: null,
    createdAt: new Date(),
    ...over,
  }) as Notification;

async function buildService(
  prismaMock: object,
  push: { enabled: boolean; send: jest.Mock },
  email: { enabled: boolean; send: jest.Mock },
): Promise<NotificationDeliveryService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      NotificationDeliveryService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: PushDriver, useValue: push },
      { provide: EmailDriver, useValue: email },
    ],
  }).compile();
  return module.get<NotificationDeliveryService>(NotificationDeliveryService);
}

const pushMock = (enabled: boolean) => ({ enabled, send: jest.fn() });
const emailMock = (enabled: boolean) => ({ enabled, send: jest.fn() });

describe('NotificationDeliveryService.dispatch()', () => {
  it('returns early with no prisma calls when both channels are disabled', async () => {
    const prisma = { deviceToken: { findMany: jest.fn() } };
    const push = pushMock(false);
    const email = emailMock(false);
    const svc = await buildService(prisma, push, email);

    await svc.dispatch(notification());

    expect(prisma.deviceToken.findMany).not.toHaveBeenCalled();
    expect(push.send).not.toHaveBeenCalled();
    expect(email.send).not.toHaveBeenCalled();
  });

  it('pushes to registered tokens with flattened string data', async () => {
    const prisma = {
      deviceToken: {
        findMany: jest
          .fn()
          .mockResolvedValue([{ token: 'tok-a' }, { token: 'tok-b' }]),
        deleteMany: jest.fn(),
      },
    };
    const push = pushMock(true);
    push.send.mockResolvedValue([]); // no dead tokens
    const email = emailMock(false);
    const svc = await buildService(prisma, push, email);

    await svc.dispatch(notification());

    expect(push.send).toHaveBeenCalledWith(['tok-a', 'tok-b'], {
      title: 'New ticket',
      body: 'A tenant filed a ticket',
      data: {
        type: 'TICKET_CREATED',
        notificationId: 'notif-uuid',
        ticketId: 't1',
      },
    });
    // No dead tokens → no pruning, and email is never tried.
    expect(prisma.deviceToken.deleteMany).not.toHaveBeenCalled();
    expect(email.send).not.toHaveBeenCalled();
  });

  it('prunes dead tokens reported by the push driver', async () => {
    const prisma = {
      deviceToken: {
        findMany: jest
          .fn()
          .mockResolvedValue([{ token: 'live' }, { token: 'dead' }]),
        deleteMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
    };
    const push = pushMock(true);
    push.send.mockResolvedValue(['dead']);
    const svc = await buildService(prisma, push, emailMock(false));

    await svc.dispatch(notification());

    expect(prisma.deviceToken.deleteMany).toHaveBeenCalledWith({
      where: { token: { in: ['dead'] } },
    });
  });

  it('falls back to email when there are no tokens', async () => {
    const prisma = {
      deviceToken: { findMany: jest.fn().mockResolvedValue([]) },
      user: {
        findUnique: jest
          .fn()
          .mockResolvedValue({ email: 'tenant@example.com' }),
      },
    };
    const push = pushMock(true);
    const email = emailMock(true);
    const svc = await buildService(prisma, push, email);

    await svc.dispatch(notification());

    expect(push.send).not.toHaveBeenCalled();
    expect(prisma.user.findUnique).toHaveBeenCalledWith({
      where: { id: USER_ID },
      select: { email: true },
    });
    expect(email.send).toHaveBeenCalledWith('tenant@example.com', {
      subject: 'New ticket',
      text: 'A tenant filed a ticket',
    });
  });

  it('swallows and logs errors without throwing', async () => {
    const logSpy = jest
      .spyOn(Logger.prototype, 'error')
      .mockImplementation(() => undefined);
    const prisma = {
      deviceToken: {
        findMany: jest.fn().mockRejectedValue(new Error('db down')),
      },
    };
    const svc = await buildService(prisma, pushMock(true), emailMock(false));

    await expect(svc.dispatch(notification())).resolves.toBeUndefined();
    expect(logSpy).toHaveBeenCalled();

    logSpy.mockRestore();
  });

  it('always includes type + notificationId and stringifies payload values', async () => {
    const prisma = {
      deviceToken: { findMany: jest.fn().mockResolvedValue([{ token: 't' }]) },
    };
    const push = pushMock(true);
    push.send.mockResolvedValue([]);
    const svc = await buildService(prisma, push, emailMock(false));

    await svc.dispatch(
      notification({
        id: 'n9',
        type: 'PAYMENT_DECIDED',
        payload: { amount: 1500, accepted: true } as never,
      }),
    );

    expect(push.send.mock.calls[0][1].data).toEqual({
      type: 'PAYMENT_DECIDED',
      notificationId: 'n9',
      amount: '1500',
      accepted: 'true',
    });
  });

  it('handles a null payload (type + notificationId only)', async () => {
    const prisma = {
      deviceToken: { findMany: jest.fn().mockResolvedValue([{ token: 't' }]) },
    };
    const push = pushMock(true);
    push.send.mockResolvedValue([]);
    const svc = await buildService(prisma, push, emailMock(false));

    await svc.dispatch(notification({ payload: null as never }));

    expect(push.send.mock.calls[0][1].data).toEqual({
      type: 'TICKET_CREATED',
      notificationId: 'notif-uuid',
    });
  });
});
