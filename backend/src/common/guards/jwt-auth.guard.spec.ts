import { ExecutionContext, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { PrismaService } from '../../prisma/prisma.service';
import { JwtAuthGuard } from './jwt-auth.guard';

const USER_ID = 'user-uuid';

function buildContext(request: Record<string, unknown>): ExecutionContext {
  return {
    getHandler: () => ({}),
    getClass: () => ({}),
    switchToHttp: () => ({ getRequest: () => request }),
  } as unknown as ExecutionContext;
}

describe('JwtAuthGuard', () => {
  let verifyAsync: jest.Mock;
  let findUnique: jest.Mock;
  let reflector: { getAllAndOverride: jest.Mock };
  let guard: JwtAuthGuard;

  beforeEach(() => {
    verifyAsync = jest.fn().mockResolvedValue({ sub: USER_ID, role: 'TENANT' });
    findUnique = jest.fn().mockResolvedValue({ active: true });
    reflector = { getAllAndOverride: jest.fn().mockReturnValue(false) };
    guard = new JwtAuthGuard(
      { verifyAsync } as unknown as JwtService,
      {
        getOrThrow: jest.fn().mockReturnValue('jwt-secret'),
      } as unknown as ConfigService,
      reflector as unknown as Reflector,
      { user: { findUnique } } as unknown as PrismaService,
    );
  });

  const request = (authorization?: string) => ({
    headers: authorization ? { authorization } : {},
  });

  it('lets @Public routes through without touching JWT or DB', async () => {
    reflector.getAllAndOverride.mockReturnValue(true);

    await expect(guard.canActivate(buildContext(request()))).resolves.toBe(
      true,
    );
    expect(verifyAsync).not.toHaveBeenCalled();
    expect(findUnique).not.toHaveBeenCalled();
  });

  it('401s when the Authorization header is missing or not Bearer', async () => {
    await expect(guard.canActivate(buildContext(request()))).rejects.toThrow(
      new UnauthorizedException('Missing access token'),
    );
    await expect(
      guard.canActivate(buildContext(request('Basic abc'))),
    ).rejects.toThrow(new UnauthorizedException('Missing access token'));
  });

  it('401s on an invalid/expired token and never hits the DB', async () => {
    verifyAsync.mockRejectedValue(new Error('jwt expired'));

    await expect(
      guard.canActivate(buildContext(request('Bearer bad'))),
    ).rejects.toThrow(
      new UnauthorizedException('Invalid or expired access token'),
    );
    expect(findUnique).not.toHaveBeenCalled();
  });

  it('accepts a valid token for an active user and attaches request.user', async () => {
    const req = request('Bearer good');

    await expect(guard.canActivate(buildContext(req))).resolves.toBe(true);

    expect(verifyAsync).toHaveBeenCalledWith('good', { secret: 'jwt-secret' });
    // The per-request active check is a single PK lookup selecting only `active`.
    expect(findUnique).toHaveBeenCalledWith({
      where: { id: USER_ID },
      select: { active: true },
    });
    expect((req as { user?: unknown }).user).toEqual({
      id: USER_ID,
      role: 'TENANT',
    });
  });

  it('401s when the user was suspended after the token was issued', async () => {
    findUnique.mockResolvedValue({ active: false });

    await expect(
      guard.canActivate(buildContext(request('Bearer good'))),
    ).rejects.toThrow(
      new UnauthorizedException('This account has been suspended'),
    );
  });

  it('401s when the user no longer exists (deleted after issuing)', async () => {
    findUnique.mockResolvedValue(null);
    const req = request('Bearer good');

    await expect(guard.canActivate(buildContext(req))).rejects.toThrow(
      UnauthorizedException,
    );
    // request.user must never be attached for a dead account.
    expect((req as { user?: unknown }).user).toBeUndefined();
  });
});
