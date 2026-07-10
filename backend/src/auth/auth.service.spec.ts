import {
  BadRequestException,
  ConflictException,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { Test, TestingModule } from '@nestjs/testing';
import { Prisma, Role } from '@prisma/client';
import * as bcrypt from 'bcrypt';
import { createHash } from 'crypto';
import { EmailDriver } from '../notifications/delivery/email.driver';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { AuthService, REFRESH_REUSE_GRACE_MS } from './auth.service';

// bcrypt's CJS exports are non-configurable, so jest.spyOn cannot replace them.
// Mock the module wholesale instead — fast, deterministic (no real hashing) and
// re-pointable per test via the typed references below.
jest.mock('bcrypt', () => ({
  hash: jest.fn(),
  compare: jest.fn(),
}));
const hashSpy = bcrypt.hash as jest.Mock;
const compareSpy = bcrypt.compare as jest.Mock;

const OWNER_ID = 'owner-uuid';
const USER_ID = 'user-uuid';
const TENANCY_ID = 'tenancy-uuid';
const INVITE_ID = 'invite-uuid';

// Mocked once and reset per test so notify assertions are isolated.
const notifications = { create: jest.fn() };

// Shared SMTP driver (same instance NotificationDeliveryService uses). Plain
// mutable `enabled` so individual tests can flip the env-gate on.
const email = { enabled: false, send: jest.fn() };

// JwtService.signAsync always yields a fixed token so we assert on the value,
// not on JWT crypto; ConfigService returns a secret + the ttl defaults.
const jwt = { signAsync: jest.fn().mockResolvedValue('access') };
const config = {
  getOrThrow: jest.fn().mockReturnValue('jwt-secret'),
  get: jest.fn((_key: string, fallback?: unknown) => fallback),
};

beforeEach(() => {
  notifications.create.mockReset();
  email.enabled = false;
  email.send.mockReset();
  jwt.signAsync.mockClear();
  jwt.signAsync.mockResolvedValue('access');
  config.getOrThrow.mockClear();
  config.get.mockClear();
  hashSpy.mockReset();
  hashSpy.mockResolvedValue('hashed-pw');
  compareSpy.mockReset();
  compareSpy.mockResolvedValue(true);
});

async function buildService(prismaMock: object): Promise<AuthService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      AuthService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: JwtService, useValue: jwt },
      { provide: ConfigService, useValue: config },
      { provide: NotificationsService, useValue: notifications },
      { provide: EmailDriver, useValue: email },
    ],
  }).compile();
  return module.get<AuthService>(AuthService);
}

const sha256 = (value: string) =>
  createHash('sha256').update(value).digest('hex');

const activeUser = () => ({
  id: USER_ID,
  role: Role.TENANT,
  email: 'tenant@example.com',
  name: 'Tenant',
  phone: '0900',
  passwordHash: 'hashed',
  active: true,
  mustChangePassword: false,
});

const openInvite = () => ({
  id: INVITE_ID,
  tenancyId: TENANCY_ID,
  usedAt: null,
  expiresAt: new Date(Date.now() + 60 * 60 * 1000),
  tenancy: {
    status: 'INVITED',
    room: { name: 'Room A', house: { ownerId: OWNER_ID } },
  },
});

const registerDto = () => ({
  inviteCode: '  abc123 ',
  email: 'NewTenant@Example.com',
  password: 'password123',
  name: 'New Tenant',
  phone: '0917',
});

describe('AuthService.register()', () => {
  it('throws BadRequest for a missing invite code', async () => {
    const prisma = {
      inviteCode: { findUnique: jest.fn().mockResolvedValue(null) },
      user: { findUnique: jest.fn() },
    };
    const svc = await buildService(prisma);

    await expect(svc.register(registerDto())).rejects.toThrow(
      BadRequestException,
    );
    // Code is trimmed + upper-cased before lookup.
    expect(prisma.inviteCode.findUnique).toHaveBeenCalledWith(
      expect.objectContaining({ where: { code: 'ABC123' } }),
    );
  });

  it('throws BadRequest for an already-used invite', async () => {
    const prisma = {
      inviteCode: {
        findUnique: jest
          .fn()
          .mockResolvedValue({ ...openInvite(), usedAt: new Date() }),
      },
      user: { findUnique: jest.fn() },
    };
    const svc = await buildService(prisma);

    await expect(svc.register(registerDto())).rejects.toThrow(
      BadRequestException,
    );
  });

  it('throws BadRequest for an expired invite', async () => {
    const prisma = {
      inviteCode: {
        findUnique: jest.fn().mockResolvedValue({
          ...openInvite(),
          expiresAt: new Date(Date.now() - 1000),
        }),
      },
      user: { findUnique: jest.fn() },
    };
    const svc = await buildService(prisma);

    await expect(svc.register(registerDto())).rejects.toThrow(
      BadRequestException,
    );
  });

  it('throws BadRequest when the tenancy is no longer INVITED', async () => {
    const prisma = {
      inviteCode: {
        findUnique: jest.fn().mockResolvedValue({
          ...openInvite(),
          tenancy: { ...openInvite().tenancy, status: 'ACTIVE' },
        }),
      },
      user: { findUnique: jest.fn() },
    };
    const svc = await buildService(prisma);

    await expect(svc.register(registerDto())).rejects.toThrow(
      BadRequestException,
    );
  });

  it('throws Conflict when the email is already registered', async () => {
    const prisma = {
      inviteCode: { findUnique: jest.fn().mockResolvedValue(openInvite()) },
      user: { findUnique: jest.fn().mockResolvedValue({ id: 'existing' }) },
    };
    const svc = await buildService(prisma);

    await expect(svc.register(registerDto())).rejects.toThrow(
      ConflictException,
    );
    // Email is lower-cased before the existence check.
    expect(prisma.user.findUnique).toHaveBeenCalledWith({
      where: { email: 'newtenant@example.com' },
    });
  });

  /** Transaction-path mock: conditional invite consumption + user/tenancy writes. */
  function registrationTx() {
    const tx = {
      user: {
        create: jest.fn().mockResolvedValue({ ...activeUser(), id: USER_ID }),
      },
      tenancy: { update: jest.fn().mockResolvedValue({}) },
      inviteCode: { updateMany: jest.fn().mockResolvedValue({ count: 1 }) },
    };
    const prisma = {
      inviteCode: { findUnique: jest.fn().mockResolvedValue(openInvite()) },
      user: { findUnique: jest.fn().mockResolvedValue(null) },
      // Invoke the callback with our tx mock, mirroring a real $transaction.
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
      refreshToken: { create: jest.fn().mockResolvedValue({}) },
    };
    return { prisma, tx };
  }

  it('runs the transaction, consumes the invite conditionally, activates the tenancy, notifies the owner and returns tokens', async () => {
    const { prisma, tx } = registrationTx();
    const svc = await buildService(prisma);

    const result = await svc.register(registerDto());

    expect(hashSpy).toHaveBeenCalledWith('password123', 10);
    expect(prisma.$transaction).toHaveBeenCalledTimes(1);
    // The invite is burned with a conditional write INSIDE the transaction —
    // the `usedAt: null` filter is what makes concurrent registrations safe.
    const consumeArg = tx.inviteCode.updateMany.mock.calls[0][0];
    expect(consumeArg.where).toEqual({ id: INVITE_ID, usedAt: null });
    expect(consumeArg.data.usedAt).toBeInstanceOf(Date);
    // Tenancy is bound to the new user and flipped ACTIVE.
    expect(tx.tenancy.update).toHaveBeenCalledWith({
      where: { id: TENANCY_ID },
      data: { userId: USER_ID, status: 'ACTIVE' },
    });
    // Owner is notified the invite was accepted.
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: OWNER_ID,
        type: 'TENANCY_JOINED',
        payload: { tenancyId: TENANCY_ID },
      }),
    );
    expect(result.accessToken).toBe('access');
    expect(typeof result.refreshToken).toBe('string');
    expect(result.user).toMatchObject({ id: USER_ID, role: Role.TENANT });
  });

  it('race: a concurrent registration consumed the invite first → 409, no user/tenancy write', async () => {
    const { prisma, tx } = registrationTx();
    // Both requests passed the usedAt pre-check; this one loses the
    // conditional write inside the transaction.
    tx.inviteCode.updateMany.mockResolvedValue({ count: 0 });
    const svc = await buildService(prisma);

    await expect(svc.register(registerDto())).rejects.toThrow(
      new ConflictException('This invite code has already been used'),
    );
    expect(tx.user.create).not.toHaveBeenCalled();
    expect(tx.tenancy.update).not.toHaveBeenCalled();
    expect(notifications.create).not.toHaveBeenCalled();
  });

  it('race: a concurrent signup took the email first (P2002) → 409, not a 500', async () => {
    const { prisma, tx } = registrationTx();
    tx.user.create.mockRejectedValue(
      new Prisma.PrismaClientKnownRequestError('Unique constraint failed', {
        code: 'P2002',
        clientVersion: 'test',
      }),
    );
    const svc = await buildService(prisma);

    await expect(svc.register(registerDto())).rejects.toThrow(
      new ConflictException('Email is already registered'),
    );
    expect(tx.tenancy.update).not.toHaveBeenCalled();
    expect(notifications.create).not.toHaveBeenCalled();
  });

  it('rethrows non-P2002 transaction errors untouched', async () => {
    const { prisma, tx } = registrationTx();
    tx.user.create.mockRejectedValue(new Error('connection lost'));
    const svc = await buildService(prisma);

    await expect(svc.register(registerDto())).rejects.toThrow(
      'connection lost',
    );
  });
});

describe('AuthService.login()', () => {
  const loginDto = () => ({ email: 'Tenant@Example.com', password: 'pw' });

  it('throws Unauthorized for an unknown user', async () => {
    const prisma = {
      user: { findUnique: jest.fn().mockResolvedValue(null) },
    };
    const svc = await buildService(prisma);

    await expect(svc.login(loginDto())).rejects.toThrow(UnauthorizedException);
    // Email is normalized to lower-case before lookup.
    expect(prisma.user.findUnique).toHaveBeenCalledWith({
      where: { email: 'tenant@example.com' },
    });
  });

  it('unknown email still burns a bcrypt compare against the dummy hash (no timing oracle) with the identical error', async () => {
    const prisma = {
      user: { findUnique: jest.fn().mockResolvedValue(null) },
    };
    const svc = await buildService(prisma);

    await expect(svc.login(loginDto())).rejects.toThrow(
      'Incorrect email or password',
    );
    // The compare ran even though no user exists — against a static bcrypt
    // hash, so unknown-email and wrong-password take the same time.
    expect(compareSpy).toHaveBeenCalledTimes(1);
    const [password, hash] = compareSpy.mock.calls[0] as [string, string];
    expect(password).toBe('pw');
    expect(hash).toMatch(/^\$2b\$10\$/);
  });

  it('wrong password and unknown email throw the exact same message', async () => {
    compareSpy.mockResolvedValue(false);
    const withUser = await buildService({
      user: { findUnique: jest.fn().mockResolvedValue(activeUser()) },
    });
    const withoutUser = await buildService({
      user: { findUnique: jest.fn().mockResolvedValue(null) },
    });

    const errors: string[] = [];
    for (const svc of [withUser, withoutUser]) {
      errors.push(
        await svc.login(loginDto()).then(
          () => 'no error',
          (e: Error) => e.message,
        ),
      );
    }
    expect(errors[0]).toBe(errors[1]);
    expect(errors[0]).toBe('Incorrect email or password');
  });

  it('throws Unauthorized on a wrong password', async () => {
    compareSpy.mockResolvedValue(false);
    const prisma = {
      user: { findUnique: jest.fn().mockResolvedValue(activeUser()) },
    };
    const svc = await buildService(prisma);

    await expect(svc.login(loginDto())).rejects.toThrow(UnauthorizedException);
  });

  it('throws Unauthorized for a suspended (inactive) account', async () => {
    const prisma = {
      user: {
        findUnique: jest
          .fn()
          .mockResolvedValue({ ...activeUser(), active: false }),
      },
    };
    const svc = await buildService(prisma);

    await expect(svc.login(loginDto())).rejects.toThrow(UnauthorizedException);
  });

  it('returns tokens on a valid login', async () => {
    const prisma = {
      user: { findUnique: jest.fn().mockResolvedValue(activeUser()) },
      refreshToken: { create: jest.fn().mockResolvedValue({}) },
    };
    const svc = await buildService(prisma);

    const result = await svc.login(loginDto());

    expect(result.accessToken).toBe('access');
    expect(typeof result.refreshToken).toBe('string');
    expect(prisma.refreshToken.create).toHaveBeenCalled();
    // Additive login payload field — false for a normal account.
    expect(result.user.mustChangePassword).toBe(false);
  });

  it('surfaces mustChangePassword=true after an admin-issued temp password', async () => {
    const prisma = {
      user: {
        findUnique: jest
          .fn()
          .mockResolvedValue({ ...activeUser(), mustChangePassword: true }),
      },
      refreshToken: { create: jest.fn().mockResolvedValue({}) },
    };
    const svc = await buildService(prisma);

    const result = await svc.login(loginDto());

    expect(result.user.mustChangePassword).toBe(true);
  });
});

describe('AuthService.refresh()', () => {
  const storedToken = () => ({
    id: 'rt-id',
    userId: USER_ID,
    expiresAt: new Date(Date.now() + 60 * 60 * 1000),
    rotatedAt: null as Date | null,
    user: activeUser(),
  });

  /** Prisma mock for the rotation paths: findUnique + tx(update/deleteMany/create). */
  function rotationPrisma(stored: ReturnType<typeof storedToken>) {
    const tx = {
      refreshToken: {
        update: jest.fn().mockResolvedValue({}),
        deleteMany: jest.fn().mockResolvedValue({ count: 0 }),
        create: jest.fn().mockResolvedValue({}),
      },
    };
    const prisma = {
      refreshToken: {
        findUnique: jest.fn().mockResolvedValue(stored),
        delete: jest.fn().mockResolvedValue({}),
        create: jest.fn().mockResolvedValue({}),
      },
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
    };
    return { prisma, tx };
  }

  it('throws Unauthorized for an unknown refresh token', async () => {
    const prisma = {
      refreshToken: { findUnique: jest.fn().mockResolvedValue(null) },
    };
    const svc = await buildService(prisma);

    await expect(svc.refresh('raw')).rejects.toThrow(UnauthorizedException);
  });

  it('throws Unauthorized for an expired refresh token', async () => {
    const prisma = {
      refreshToken: {
        findUnique: jest.fn().mockResolvedValue({
          ...storedToken(),
          expiresAt: new Date(Date.now() - 1000),
        }),
      },
    };
    const svc = await buildService(prisma);

    await expect(svc.refresh('raw')).rejects.toThrow(UnauthorizedException);
  });

  it('kills the session and throws when the user was suspended after issuing', async () => {
    const prisma = {
      refreshToken: {
        findUnique: jest.fn().mockResolvedValue({
          ...storedToken(),
          user: { ...activeUser(), active: false },
        }),
        delete: jest.fn().mockResolvedValue({}),
      },
    };
    const svc = await buildService(prisma);

    await expect(svc.refresh('raw')).rejects.toThrow(UnauthorizedException);
    expect(prisma.refreshToken.delete).toHaveBeenCalledWith({
      where: { id: 'rt-id' },
    });
  });

  it('first use rotates: marks the row rotated (not deleted) and issues a new pair', async () => {
    const { prisma, tx } = rotationPrisma(storedToken());
    const svc = await buildService(prisma);

    const result = await svc.refresh('raw');

    // The used row is stamped, kept for the grace window — never deleted here.
    expect(tx.refreshToken.update).toHaveBeenCalledWith({
      where: { id: 'rt-id' },
      data: { rotatedAt: expect.any(Date) as Date },
    });
    expect(prisma.refreshToken.delete).not.toHaveBeenCalled();
    // Housekeeping sweeps only rows whose grace window has lapsed.
    const sweep = tx.refreshToken.deleteMany.mock.calls[0][0] as {
      where: { userId: string; rotatedAt: { lt: Date } };
    };
    expect(sweep.where.userId).toBe(USER_ID);
    expect(sweep.where.rotatedAt.lt).toBeInstanceOf(Date);
    // New pair is minted inside the same transaction.
    expect(tx.refreshToken.create).toHaveBeenCalled();
    expect(result.accessToken).toBe('access');
    expect(typeof result.refreshToken).toBe('string');
  });

  it('grace window: two refreshes with the same token BOTH succeed with different new tokens', async () => {
    const rotated = {
      ...storedToken(),
      rotatedAt: new Date(Date.now() - 5000), // rotated 5s ago, inside 10s grace
    };
    const { prisma, tx } = rotationPrisma(rotated);
    const svc = await buildService(prisma);

    const first = await svc.refresh('raw');
    const second = await svc.refresh('raw');

    expect(first.refreshToken).not.toBe(second.refreshToken);
    // Grace reuse leaves the anchor row untouched: no re-stamp, no delete.
    expect(tx.refreshToken.update).not.toHaveBeenCalled();
    expect(prisma.refreshToken.delete).not.toHaveBeenCalled();
    // Each reuse minted its own new row (outside a transaction).
    expect(prisma.refreshToken.create).toHaveBeenCalledTimes(2);
  });

  it('reuse after the grace window: deletes the row and throws the invalid-token 401', async () => {
    const stale = {
      ...storedToken(),
      rotatedAt: new Date(Date.now() - REFRESH_REUSE_GRACE_MS - 1000),
    };
    const { prisma } = rotationPrisma(stale);
    const svc = await buildService(prisma);

    await expect(svc.refresh('raw')).rejects.toThrow(
      'Refresh token is invalid or expired',
    );
    expect(prisma.refreshToken.delete).toHaveBeenCalledWith({
      where: { id: 'rt-id' },
    });
    expect(prisma.refreshToken.create).not.toHaveBeenCalled();
  });
});

describe('AuthService.logout()', () => {
  it('deletes every refresh token for the user when no token is given', async () => {
    const prisma = {
      refreshToken: { deleteMany: jest.fn().mockResolvedValue({ count: 2 }) },
    };
    const svc = await buildService(prisma);

    await svc.logout(USER_ID);

    expect(prisma.refreshToken.deleteMany).toHaveBeenCalledWith({
      where: { userId: USER_ID },
    });
  });

  it('per-device: revokes only the session owning the given refresh token (hashed lookup)', async () => {
    const prisma = {
      refreshToken: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
    };
    const svc = await buildService(prisma);

    await svc.logout(USER_ID, 'raw-refresh-token');

    // SHA-256-at-rest, and still scoped to the caller so a stolen token
    // string can never kill another user's session through this path.
    expect(prisma.refreshToken.deleteMany).toHaveBeenCalledWith({
      where: { userId: USER_ID, tokenHash: sha256('raw-refresh-token') },
    });
  });
});

describe('AuthService.changePassword()', () => {
  const dto = () => ({ currentPassword: 'old-pw', newPassword: 'new-pw-123' });

  it('wrong current password → 400 and NO tokens are revoked', async () => {
    compareSpy.mockResolvedValue(false);
    const prisma = {
      user: {
        findUniqueOrThrow: jest.fn().mockResolvedValue(activeUser()),
        update: jest.fn(),
      },
      refreshToken: { deleteMany: jest.fn(), create: jest.fn() },
    };
    const svc = await buildService(prisma);

    await expect(svc.changePassword(USER_ID, dto())).rejects.toThrow(
      new BadRequestException('Current password is incorrect'),
    );
    expect(compareSpy).toHaveBeenCalledWith('old-pw', 'hashed');
    expect(prisma.user.update).not.toHaveBeenCalled();
    expect(prisma.refreshToken.deleteMany).not.toHaveBeenCalled();
  });

  it('success: updates the hash, clears mustChangePassword, revokes ALL tokens, returns a login-shaped pair', async () => {
    // Temp-password account: the flag is set until this very call clears it.
    const prisma = {
      user: {
        findUniqueOrThrow: jest
          .fn()
          .mockResolvedValue({ ...activeUser(), mustChangePassword: true }),
        update: jest
          .fn()
          .mockResolvedValue({ ...activeUser(), mustChangePassword: false }),
      },
      refreshToken: {
        deleteMany: jest.fn().mockResolvedValue({ count: 3 }),
        create: jest.fn().mockResolvedValue({}),
      },
    };
    const svc = await buildService(prisma);

    const result = await svc.changePassword(USER_ID, dto());

    expect(hashSpy).toHaveBeenCalledWith('new-pw-123', 10);
    expect(prisma.user.update).toHaveBeenCalledWith({
      where: { id: USER_ID },
      data: { passwordHash: 'hashed-pw', mustChangePassword: false },
    });
    // Every session dies…
    expect(prisma.refreshToken.deleteMany).toHaveBeenCalledWith({
      where: { userId: USER_ID },
    });
    // …then this device gets a fresh pair in the same shape login returns.
    expect(prisma.refreshToken.create).toHaveBeenCalled();
    expect(result.accessToken).toBe('access');
    expect(typeof result.refreshToken).toBe('string');
    expect(result.user).toMatchObject({ id: USER_ID, role: Role.TENANT });
    // The response reflects the POST-update row: the rotation prompt is over.
    expect(result.user.mustChangePassword).toBe(false);
  });
});

describe('AuthService.forgotPassword()', () => {
  function forgotPrisma(user: ReturnType<typeof activeUser> | null) {
    return {
      user: { findUnique: jest.fn().mockResolvedValue(user) },
      passwordResetCode: {
        deleteMany: jest.fn().mockResolvedValue({ count: 0 }),
        create: jest.fn().mockResolvedValue({}),
      },
      $transaction: jest.fn((ops: unknown[]) => Promise.all(ops)),
    };
  }

  it('unknown email → still resolves {} and writes no code row', async () => {
    const prisma = forgotPrisma(null);
    const svc = await buildService(prisma);

    await expect(
      svc.forgotPassword({ email: 'Nobody@Example.com' }),
    ).resolves.toEqual({});
    // Email is normalized like login's.
    expect(prisma.user.findUnique).toHaveBeenCalledWith({
      where: { email: 'nobody@example.com' },
    });
    expect(prisma.passwordResetCode.create).not.toHaveBeenCalled();
    expect(email.send).not.toHaveBeenCalled();
  });

  it('suspended account → resolves {} without a code row', async () => {
    const prisma = forgotPrisma({ ...activeUser(), active: false });
    const svc = await buildService(prisma);

    await expect(
      svc.forgotPassword({ email: 'tenant@example.com' }),
    ).resolves.toEqual({});
    expect(prisma.passwordResetCode.create).not.toHaveBeenCalled();
  });

  it('active account: supersedes old codes, stores only a SHA-256 hash (~15 min expiry) and emails the code', async () => {
    email.enabled = true;
    email.send.mockResolvedValue(undefined);
    const prisma = forgotPrisma(activeUser());
    const svc = await buildService(prisma);

    await expect(
      svc.forgotPassword({ email: 'tenant@example.com' }),
    ).resolves.toEqual({});

    // Outstanding unused codes are invalidated first.
    expect(prisma.passwordResetCode.deleteMany).toHaveBeenCalledWith({
      where: { userId: USER_ID, usedAt: null },
    });
    const created = prisma.passwordResetCode.create.mock.calls[0][0] as {
      data: { userId: string; codeHash: string; expiresAt: Date };
    };
    expect(created.data.userId).toBe(USER_ID);
    expect(created.data.codeHash).toMatch(/^[0-9a-f]{64}$/); // hash, never plaintext
    const ttl = created.data.expiresAt.getTime() - Date.now();
    expect(ttl).toBeGreaterThan(14 * 60 * 1000);
    expect(ttl).toBeLessThanOrEqual(15 * 60 * 1000);

    // The emailed 6-digit code is exactly what was hashed.
    expect(email.send).toHaveBeenCalledTimes(1);
    const [to, message] = email.send.mock.calls[0] as [
      string,
      { subject: string; text: string },
    ];
    expect(to).toBe('tenant@example.com');
    const code = /\b(\d{6})\b/.exec(message.text)?.[1];
    expect(code).toBeDefined();
    expect(sha256(code!)).toBe(created.data.codeHash);
  });
});

describe('AuthService.resetPassword()', () => {
  const CODE = '123456';
  const resetRow = () => ({
    id: 'prc-id',
    userId: USER_ID,
    codeHash: sha256(CODE),
    expiresAt: new Date(Date.now() + 10 * 60 * 1000),
    usedAt: null,
    attempts: 0,
  });

  function resetPrisma(overrides?: {
    user?: ReturnType<typeof activeUser> | null;
    reset?: ReturnType<typeof resetRow> | null;
  }) {
    return {
      user: {
        findUnique: jest
          .fn()
          .mockResolvedValue(
            overrides && 'user' in overrides ? overrides.user : activeUser(),
          ),
        update: jest.fn().mockResolvedValue({}),
      },
      passwordResetCode: {
        findFirst: jest
          .fn()
          .mockResolvedValue(
            overrides && 'reset' in overrides ? overrides.reset : resetRow(),
          ),
        update: jest.fn().mockResolvedValue({}),
      },
      refreshToken: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      $transaction: jest.fn((ops: unknown[]) => Promise.all(ops)),
    };
  }

  const dto = (code = CODE) => ({
    email: 'Tenant@Example.com',
    code,
    newPassword: 'brand-new-pw',
  });

  it('unknown email → generic 400 (no account oracle)', async () => {
    const prisma = resetPrisma({ user: null });
    const svc = await buildService(prisma);

    await expect(svc.resetPassword(dto())).rejects.toThrow(
      new BadRequestException('Invalid or expired code'),
    );
  });

  it('no outstanding code → generic 400; lookup enforces single-use (usedAt null)', async () => {
    const prisma = resetPrisma({ reset: null });
    const svc = await buildService(prisma);

    await expect(svc.resetPassword(dto())).rejects.toThrow(
      'Invalid or expired code',
    );
    // A used code never comes back from this lookup — that IS single-use.
    expect(prisma.passwordResetCode.findFirst).toHaveBeenCalledWith({
      where: { userId: USER_ID, usedAt: null },
      orderBy: { createdAt: 'desc' },
    });
  });

  it('expired code → generic 400 and no attempt counting', async () => {
    const prisma = resetPrisma({
      reset: { ...resetRow(), expiresAt: new Date(Date.now() - 1000) },
    });
    const svc = await buildService(prisma);

    await expect(svc.resetPassword(dto())).rejects.toThrow(
      'Invalid or expired code',
    );
    expect(prisma.passwordResetCode.update).not.toHaveBeenCalled();
    expect(prisma.user.update).not.toHaveBeenCalled();
  });

  it('wrong code → increments attempts and 400s without touching the password', async () => {
    const prisma = resetPrisma();
    const svc = await buildService(prisma);

    await expect(svc.resetPassword(dto('654321'))).rejects.toThrow(
      'Invalid or expired code',
    );
    expect(prisma.passwordResetCode.update).toHaveBeenCalledWith({
      where: { id: 'prc-id' },
      data: { attempts: { increment: 1 } },
    });
    expect(prisma.user.update).not.toHaveBeenCalled();
    expect(prisma.refreshToken.deleteMany).not.toHaveBeenCalled();
  });

  it('5th failure invalidates the code: even the CORRECT code is rejected afterwards', async () => {
    // 5th wrong attempt just happened → attempts is at the cap.
    const prisma = resetPrisma({ reset: { ...resetRow(), attempts: 5 } });
    const svc = await buildService(prisma);

    await expect(svc.resetPassword(dto(CODE))).rejects.toThrow(
      'Invalid or expired code',
    );
    // Rejected before hash comparison — no further counting, no password change.
    expect(prisma.passwordResetCode.update).not.toHaveBeenCalled();
    expect(prisma.user.update).not.toHaveBeenCalled();
  });

  it('success: marks the code used, updates the hash, revokes every session, returns {}', async () => {
    const prisma = resetPrisma();
    const svc = await buildService(prisma);

    await expect(svc.resetPassword(dto())).resolves.toEqual({});

    expect(hashSpy).toHaveBeenCalledWith('brand-new-pw', 10);
    // Single-use: the code is burned…
    const burn = prisma.passwordResetCode.update.mock.calls[0][0] as {
      where: { id: string };
      data: { usedAt: Date };
    };
    expect(burn.where).toEqual({ id: 'prc-id' });
    expect(burn.data.usedAt).toBeInstanceOf(Date);
    // …the hash is swapped (a self-chosen password also clears any pending
    // admin-issued temp-password rotation)…
    expect(prisma.user.update).toHaveBeenCalledWith({
      where: { id: USER_ID },
      data: { passwordHash: 'hashed-pw', mustChangePassword: false },
    });
    // …and every refresh token dies (no auto-login).
    expect(prisma.refreshToken.deleteMany).toHaveBeenCalledWith({
      where: { userId: USER_ID },
    });
    expect(prisma.$transaction).toHaveBeenCalledTimes(1);
  });
});

describe('AuthService.me()', () => {
  it('selects the profile fields and returns the row', async () => {
    const profile = { id: USER_ID, role: Role.TENANT, email: 'a@b.c' };
    const prisma = {
      user: { findUniqueOrThrow: jest.fn().mockResolvedValue(profile) },
    };
    const svc = await buildService(prisma);

    const result = await svc.me(USER_ID);

    expect(result).toBe(profile);
    const arg = prisma.user.findUniqueOrThrow.mock.calls[0][0];
    expect(arg.where).toEqual({ id: USER_ID });
    expect(arg.select).toMatchObject({
      id: true,
      role: true,
      email: true,
      name: true,
      phone: true,
      mustChangePassword: true,
      avatarPath: true,
      permanentAddress: true,
      idType: true,
      idNumber: true,
    });
  });
});
