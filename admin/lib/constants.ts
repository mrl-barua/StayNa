// Shared between the edge middleware and the server-side BFF. Kept free of
// next/headers so it can be imported in middleware without pulling server-only
// APIs into the edge bundle.

// In production every session cookie gets the `__Host-` prefix: the browser
// then refuses to accept it unless it is Secure, Path=/ and Domain-less —
// exactly how setSession() writes them — which blocks subdomain/sibling-host
// cookie planting. The prefix is gated on NODE_ENV because `__Host-` cookies
// are silently dropped over plain http in dev (same gate as the `secure` flag).
const COOKIE_PREFIX = process.env.NODE_ENV === "production" ? "__Host-" : "";

export const ACCESS_COOKIE = `${COOKIE_PREFIX}stayna_admin_access`;
export const REFRESH_COOKIE = `${COOKIE_PREFIX}stayna_admin_refresh`;
/**
 * Set once at login (value = epoch-ms of login) and never rotated by token
 * refresh, so it marks the true start of the session.
 */
export const SESSION_START_COOKIE = `${COOKIE_PREFIX}stayna_admin_session_start`;

/**
 * Absolute session cap for the super-admin console: 12 hours after login the
 * session ends no matter how active it was, and the admin must sign in again.
 * Enforced in three layers: the session-start cookie's own maxAge, the edge
 * middleware (page loads), and apiFetch (API routes — refuses to proxy or
 * refresh once the cap has passed). The refresh cookie's maxAge is also capped
 * to this value, which doubles as the idle timeout: token rotation re-sets it,
 * so an idle console signs out after 12 h even without the absolute check.
 */
export const SESSION_MAX_AGE_S = 60 * 60 * 12;

/** True when the session-start cookie is missing or older than the cap. */
export function sessionCapExceeded(startValue: string | undefined): boolean {
  const started = Number(startValue);
  if (!Number.isFinite(started)) return true;
  return Date.now() - started > SESSION_MAX_AGE_S * 1000;
}
