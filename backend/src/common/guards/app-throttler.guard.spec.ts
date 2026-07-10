import { Reflector } from '@nestjs/core';
import { ThrottlerStorage } from '@nestjs/throttler';
import { AppThrottlerGuard } from './app-throttler.guard';

describe('AppThrottlerGuard.getTracker()', () => {
  const guard = new AppThrottlerGuard(
    { throttlers: [] },
    {} as ThrottlerStorage,
    new Reflector(),
  );

  // getTracker is protected — reach it via an index access, same instance.
  const track = (req: Record<string, unknown>): Promise<string> =>
    (
      guard as unknown as {
        getTracker: (r: Record<string, unknown>) => Promise<string>;
      }
    ).getTracker(req);

  const post = (path: string, body: unknown, ip = '203.0.113.7') => ({
    method: 'POST',
    path,
    ip,
    body,
  });

  it.each([
    ['/auth/login'],
    ['/auth/forgot-password'],
    ['/auth/reset-password'],
    ['/auth/verify-email'],
    ['/auth/resend-verification'],
  ])('keys %s by the normalized body email, not the IP', async (path) => {
    await expect(
      track(post(path, { email: '  Tenant@Example.COM ' })),
    ).resolves.toBe('email:tenant@example.com');
  });

  it('the same account maps to the same bucket across different IPs (CGNAT-proof)', async () => {
    const a = await track(
      post('/auth/login', { email: 'x@y.ph' }, '203.0.113.1'),
    );
    const b = await track(
      post('/auth/login', { email: 'X@Y.PH' }, '198.51.100.2'),
    );
    expect(a).toBe(b);
  });

  it('falls back to the IP when the body has no usable email', async () => {
    await expect(track(post('/auth/login', {}))).resolves.toBe('203.0.113.7');
    await expect(track(post('/auth/login', { email: '   ' }))).resolves.toBe(
      '203.0.113.7',
    );
    await expect(track(post('/auth/login', { email: 42 }))).resolves.toBe(
      '203.0.113.7',
    );
    await expect(track(post('/auth/login', undefined))).resolves.toBe(
      '203.0.113.7',
    );
  });

  it('every other route stays IP-keyed even when a body email is present', async () => {
    await expect(
      track(post('/auth/register', { email: 'x@y.ph' })),
    ).resolves.toBe('203.0.113.7');
    await expect(track(post('/waitlist', { email: 'x@y.ph' }))).resolves.toBe(
      '203.0.113.7',
    );
    await expect(
      track({
        method: 'GET',
        path: '/auth/login',
        ip: '203.0.113.7',
        body: { email: 'x@y.ph' },
      }),
    ).resolves.toBe('203.0.113.7');
  });
});
