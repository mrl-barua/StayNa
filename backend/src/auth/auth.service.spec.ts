import {
  BadRequestException,
  ConflictException,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { Test, TestingModule } from '@nestjs/testing';
import { Role } from '@prisma/client';
import * as bcrypt from 'bcrypt';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { AuthService } from './auth.service';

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

// JwtService.signAsync always yields a fixed token so we assert on the value,
// not on JWT crypto; ConfigService returns a secret + the ttl defaults.
const jwt = { signAsync: jest.fn().mockResolvedValue('access') };
const config = {
  getOrThrow: jest.fn().mockReturnValue('jwt-secret'),
  get: jest.fn((_key: string, fallback?: unknown) => fallback),
};

beforeEach(() => {
  notifications.create.mockReset();
  jwt.signAsync.mockClear();
  jwt.signAsync.mockResolvedValue('access');
  config.getOrThrow.mockClear();
  config.get.mockClear();
  hashSpy.mockReset();
  hashSpy.mockResolvedValue('hashed-pw' as never);
  compareSpy.mockReset();
  compareSpy.mockResolvedValue(true as never);
});

async function buildService(prismaMock: object): Promise<AuthService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      AuthService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: JwtService, useValue: jwt },
      { provide: ConfigService, useValue: config },
      { provide: NotificationsService, useValue: notifications },
    ],
  }).compile();
  return module.get<AuthService>(AuthService);
}

const activeUser = () => ({
  id: USER_ID,
  role: Role.TENANT,
  email: 'tenant@example.com',
  name: 'Tenant',
  phone: '0900',
  passwordHash: 'hashed',
  active: true,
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

  it('runs the transaction, marks the invite used, activates the tenancy, notifies the owner and returns tokens', async () => {
    const tx = {
      user: {
        create: jest.fn().mockResolvedValue({ ...activeUser(), id: USER_ID }),
      },
      tenancy: { update: jest.fn().mockResolvedValue({}) },
      inviteCode: { update: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      inviteCode: { findUnique: jest.fn().mockResolvedValue(openInvite()) },
      user: { findUnique: jest.fn().mockResolvedValue(null) },
      // Invoke the callback with our tx mock, mirroring a real $transaction.
      $transaction: jest.fn((cb: (t: typeof tx) => unknown) => cb(tx)),
      refreshToken: { create: jest.fn().mockResolvedValue({}) },
    };
    const svc = await buildService(prisma);

    const result = await svc.register(registerDto());

    expect(hashSpy).toHaveBeenCalledWith('password123', 10);
    expect(prisma.$transaction).toHaveBeenCalledTimes(1);
    // Tenancy is bound to the new user and flipped ACTIVE.
    expect(tx.tenancy.update).toHaveBeenCalledWith({
      where: { id: TENANCY_ID },
      data: { userId: USER_ID, status: 'ACTIVE' },
    });
    // Invite is burned with a real timestamp.
    const inviteArg = tx.inviteCode.update.mock.calls[0][0];
    expect(inviteArg.where).toEqual({ id: INVITE_ID });
    expect(inviteArg.data.usedAt).toBeInstanceOf(Date);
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

  it('throws Unauthorized on a wrong password', async () => {
    compareSpy.mockResolvedValue(false as never);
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
  });
});

describe('AuthService.refresh()', () => {
  const storedToken = () => ({
    id: 'rt-id',
    expiresAt: new Date(Date.now() + 60 * 60 * 1000),
    user: activeUser(),
  });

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

  it('rotates: deletes the old token then issues a new pair', async () => {
    const prisma = {
      refreshToken: {
        findUnique: jest.fn().mockResolvedValue(storedToken()),
        delete: jest.fn().mockResolvedValue({}),
        create: jest.fn().mockResolvedValue({}),
      },
    };
    const svc = await buildService(prisma);

    const result = await svc.refresh('raw');

    expect(prisma.refreshToken.delete).toHaveBeenCalledWith({
      where: { id: 'rt-id' },
    });
    expect(prisma.refreshToken.create).toHaveBeenCalled();
    expect(result.accessToken).toBe('access');
  });
});

describe('AuthService.logout()', () => {
  it('deletes every refresh token for the user', async () => {
    const prisma = {
      refreshToken: { deleteMany: jest.fn().mockResolvedValue({ count: 2 }) },
    };
    const svc = await buildService(prisma);

    await svc.logout(USER_ID);

    expect(prisma.refreshToken.deleteMany).toHaveBeenCalledWith({
      where: { userId: USER_ID },
    });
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
      avatarPath: true,
      permanentAddress: true,
      idType: true,
      idNumber: true,
    });
  });
});
