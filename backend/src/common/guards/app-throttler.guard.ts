import { Injectable } from '@nestjs/common';
import { ThrottlerGuard } from '@nestjs/throttler';

/**
 * Credential endpoints where the resource under attack is the ACCOUNT, not
 * the caller's address. All of them carry the target email in the body.
 */
const EMAIL_KEYED_ROUTES = new Set([
  '/auth/login',
  '/auth/forgot-password',
  '/auth/reset-password',
  '/auth/verify-email',
  '/auth/resend-verification',
]);

/**
 * Global throttler with a per-account dimension on the credential endpoints.
 *
 * IP-only keying fails both ways under PH mobile carriers' CGNAT: one
 * attacker rotates egress IPs freely, while thousands of legitimate users
 * share one. So for login/forgot/reset the tracker is the normalized body
 * email (the account being attacked), falling back to the IP when no usable
 * email is present. The existing @Throttle(5/min) limits on those routes are
 * unchanged — only the bucket key differs.
 *
 * Deliberately NOT changing `trust proxy` here: the admin BFF forwards
 * X-Forwarded-For but req.ip still resolves to the platform's egress address
 * (Caddy is the only trusted hop), so sharpening XFF handling wouldn't fix
 * account-targeted floods — the per-email key is the actual fix.
 */
interface TrackedRequest {
  method?: string;
  path?: string;
  url?: string;
  ip?: string;
  body?: { email?: unknown };
}

@Injectable()
export class AppThrottlerGuard extends ThrottlerGuard {
  protected getTracker(req: Record<string, any>): Promise<string> {
    const r = req as TrackedRequest;
    const path = r.path ?? r.url ?? '';
    if (r.method === 'POST' && EMAIL_KEYED_ROUTES.has(path)) {
      const email = r.body?.email;
      if (typeof email === 'string' && email.trim()) {
        return Promise.resolve(`email:${email.trim().toLowerCase()}`);
      }
    }
    return Promise.resolve(r.ip ?? '');
  }
}
