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

describe('NotificationDeliveryService retry', () => {
  /** Replace the real sleep so specs assert the backoff without waiting it. */
  function stubSleep(svc: NotificationDeliveryService): jest.Mock {
    const sleep = jest.fn().mockResolvedValue(undefined);
    svc.sleep = sleep;
    return sleep;
  }

  const pushPrisma = () => ({
    deviceToken: {
      findMany: jest.fn().mockResolvedValue([{ token: 'tok-a' }]),
      deleteMany: jest.fn().mockResolvedValue({ count: 1 }),
    },
  });

  let warnSpy: jest.SpyInstance;
  let errorSpy: jest.SpyInstance;

  beforeEach(() => {
    warnSpy = jest
      .spyOn(Logger.prototype, 'warn')
      .mockImplementation(() => undefined);
    errorSpy = jest
      .spyOn(Logger.prototype, 'error')
      .mockImplementation(() => undefined);
  });

  afterEach(() => {
    warnSpy.mockRestore();
    errorSpy.mockRestore();
  });

  it('success on the first try never sleeps or retries', async () => {
    const push = pushMock(true);
    push.send.mockResolvedValue([]);
    const svc = await buildService(pushPrisma(), push, emailMock(false));
    const sleep = stubSleep(svc);

    await svc.dispatch(notification());

    expect(push.send).toHaveBeenCalledTimes(1);
    expect(sleep).not.toHaveBeenCalled();
    expect(warnSpy).not.toHaveBeenCalled();
    expect(errorSpy).not.toHaveBeenCalled();
  });

  it('retries push after a transient failure and still prunes dead tokens', async () => {
    const prisma = pushPrisma();
    const push = pushMock(true);
    push.send
      .mockRejectedValueOnce(new Error('FCM unavailable'))
      .mockResolvedValueOnce(['tok-a']);
    const svc = await buildService(prisma, push, emailMock(false));
    const sleep = stubSleep(svc);

    await svc.dispatch(notification());

    expect(push.send).toHaveBeenCalledTimes(2);
    // Default schedule: 1s before the second attempt.
    expect(sleep).toHaveBeenCalledTimes(1);
    expect(sleep).toHaveBeenCalledWith(1_000);
    expect(warnSpy).toHaveBeenCalledTimes(1);
    // The successful retry's result is still honoured (dead-token pruning).
    expect(prisma.deviceToken.deleteMany).toHaveBeenCalledWith({
      where: { token: { in: ['tok-a'] } },
    });
    expect(errorSpy).not.toHaveBeenCalled();
  });

  it('gives up after 3 attempts with 1s/5s backoff and logs the final failure with context', async () => {
    const prisma = pushPrisma();
    const push = pushMock(true);
    push.send.mockRejectedValue(new Error('FCM unavailable'));
    const email = emailMock(true);
    const svc = await buildService(prisma, push, email);
    const sleep = stubSleep(svc);

    await expect(svc.dispatch(notification())).resolves.toBeUndefined();

    expect(push.send).toHaveBeenCalledTimes(3);
    expect(sleep.mock.calls).toEqual([[1_000], [5_000]]);
    expect(warnSpy).toHaveBeenCalledTimes(2);
    expect(errorSpy).toHaveBeenCalledTimes(1);
    expect(errorSpy.mock.calls[0][0]).toContain('after 3 attempts');
    expect(errorSpy.mock.calls[0][0]).toContain('notif-uuid');
    expect(errorSpy.mock.calls[0][0]).toContain(USER_ID);
    // Exhaustion means no result to act on — and no cross-channel cascade.
    expect(prisma.deviceToken.deleteMany).not.toHaveBeenCalled();
    expect(email.send).not.toHaveBeenCalled();
  });

  it('retries the email fallback after a transient SMTP failure', async () => {
    const prisma = {
      deviceToken: { findMany: jest.fn().mockResolvedValue([]) },
      user: {
        findUnique: jest
          .fn()
          .mockResolvedValue({ email: 'tenant@example.com' }),
      },
    };
    const email = emailMock(true);
    email.send
      .mockRejectedValueOnce(new Error('SMTP timeout'))
      .mockResolvedValueOnce(undefined);
    const svc = await buildService(prisma, pushMock(false), email);
    const sleep = stubSleep(svc);

    await svc.dispatch(notification());

    expect(email.send).toHaveBeenCalledTimes(2);
    expect(sleep).toHaveBeenCalledWith(1_000);
    expect(errorSpy).not.toHaveBeenCalled();
  });

  it('exhausted email retries log and give up without throwing', async () => {
    const prisma = {
      deviceToken: { findMany: jest.fn().mockResolvedValue([]) },
      user: {
        findUnique: jest
          .fn()
          .mockResolvedValue({ email: 'tenant@example.com' }),
      },
    };
    const email = emailMock(true);
    email.send.mockRejectedValue(new Error('SMTP down'));
    const svc = await buildService(prisma, pushMock(false), email);
    const sleep = stubSleep(svc);

    await expect(svc.dispatch(notification())).resolves.toBeUndefined();

    expect(email.send).toHaveBeenCalledTimes(3);
    expect(sleep.mock.calls).toEqual([[1_000], [5_000]]);
    expect(errorSpy.mock.calls[0][0]).toContain('email delivery failed');
  });

  it('config-absent channels short-circuit — no sends, no retry loop, no sleeps', async () => {
    const prisma = { deviceToken: { findMany: jest.fn() } };
    const push = pushMock(false);
    const email = emailMock(false);
    const svc = await buildService(prisma, push, email);
    const sleep = stubSleep(svc);

    await svc.dispatch(notification());

    expect(prisma.deviceToken.findMany).not.toHaveBeenCalled();
    expect(push.send).not.toHaveBeenCalled();
    expect(email.send).not.toHaveBeenCalled();
    expect(sleep).not.toHaveBeenCalled();
  });

  it('does not retry non-send errors (db lookup failure keeps the old swallow-and-log)', async () => {
    const prisma = {
      deviceToken: {
        findMany: jest.fn().mockRejectedValue(new Error('db down')),
      },
    };
    const push = pushMock(true);
    const svc = await buildService(prisma, push, emailMock(false));
    const sleep = stubSleep(svc);

    await expect(svc.dispatch(notification())).resolves.toBeUndefined();

    expect(prisma.deviceToken.findMany).toHaveBeenCalledTimes(1);
    expect(push.send).not.toHaveBeenCalled();
    expect(sleep).not.toHaveBeenCalled();
    expect(errorSpy).toHaveBeenCalledTimes(1);
  });
});
