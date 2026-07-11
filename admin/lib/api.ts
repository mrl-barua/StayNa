import { cookies, headers } from "next/headers";
import {
  ACCESS_COOKIE,
  REFRESH_COOKIE,
  SESSION_MAX_AGE_S,
  SESSION_START_COOKIE,
  sessionCapExceeded,
} from "@/lib/constants";

const DEV_FALLBACK = "http://127.0.0.1:3001";

if (!process.env.API_BASE_URL && process.env.NODE_ENV !== "production") {
  console.warn(
    `[stayna-admin] API_BASE_URL is not set — falling back to ${DEV_FALLBACK}. ` +
      "Set it in the Vercel project env (e.g. https://stayna.devmarl.tech) and redeploy.",
  );
}

/**
 * Resolve the API base URL. In production a missing API_BASE_URL throws at
 * first use — silently proxying to localhost would look like an outage while
 * actually being a misconfiguration. Dev keeps the localhost fallback, and the
 * build phase is exempt (route modules are evaluated during `next build`
 * before request-time env is relevant).
 */
function apiBase(): string {
  const url = process.env.API_BASE_URL;
  if (url) return url;
  if (
    process.env.NODE_ENV === "production" &&
    process.env.NEXT_PHASE !== "phase-production-build"
  ) {
    throw new Error(
      "[stayna-admin] API_BASE_URL is not set. Refusing to fall back to " +
        "localhost in production — set it in the environment and redeploy.",
    );
  }
  return DEV_FALLBACK;
}

/**
 * Compose the full backend URL for a path. The API now lives under /v1 — this
 * is the ONE place that prefix is applied, so every call site below (login,
 * logout, refresh, and the generic proxy fetch) stays in sync automatically.
 */
function apiUrl(path: string): string {
  return `${apiBase()}/v1${path}`;
}

// Returned when the API is unreachable (wrong/missing API_BASE_URL, API down).
const UNREACHABLE: ApiResult = {
  status: 502,
  data: { message: "Cannot reach the StayNa API. Check API_BASE_URL." },
};

const baseCookie = {
  httpOnly: true,
  secure: process.env.NODE_ENV === "production",
  sameSite: "lax" as const,
  path: "/",
};

/**
 * Rotate the token cookies (refresh flow). The refresh cookie's maxAge is the
 * session cap, not 30 days: rotation re-sets it, so it acts as the idle
 * timeout while SESSION_START_COOKIE enforces the absolute cap.
 */
export function setSession(access: string, refresh: string) {
  const jar = cookies();
  jar.set(ACCESS_COOKIE, access, { ...baseCookie, maxAge: 60 * 15 });
  jar.set(REFRESH_COOKIE, refresh, { ...baseCookie, maxAge: SESSION_MAX_AGE_S });
}

/**
 * Establish a brand-new session (login, or change-password which revokes all
 * other sessions and returns a fresh pair): sets the token cookies AND the
 * session-start marker that the absolute 12 h cap is measured from. Token
 * refresh must NOT call this — it would turn the absolute cap into a rolling
 * one.
 */
export function startSession(access: string, refresh: string) {
  cookies().set(SESSION_START_COOKIE, String(Date.now()), {
    ...baseCookie,
    maxAge: SESSION_MAX_AGE_S,
  });
  setSession(access, refresh);
}

export function clearSession() {
  const jar = cookies();
  // Expire via set() rather than delete(): browsers reject a `__Host-`
  // Set-Cookie that isn't Secure + Path=/, and delete() omits those.
  for (const name of [ACCESS_COOKIE, REFRESH_COOKIE, SESSION_START_COOKIE]) {
    jar.set(name, "", { ...baseCookie, maxAge: 0 });
  }
}

type ApiResult = { status: number; data: unknown };

/**
 * Forward the real client IP on proxied requests so backend throttling keys
 * on the browser, not on this BFF's egress IP.
 */
function withForwardedFor(h: Headers): Headers {
  const incoming = headers();
  const xff =
    incoming.get("x-forwarded-for") ?? incoming.get("x-real-ip");
  if (xff) h.set("X-Forwarded-For", xff);
  return h;
}

/**
 * CSRF second layer (cookies are already SameSite=Lax): reject mutating
 * requests that carry a cross-origin `Origin` header. Same-origin requests
 * and requests without an Origin header pass.
 */
function crossOriginRejection(): ApiResult | null {
  const h = headers();
  const origin = h.get("origin");
  if (!origin) return null;
  const host = h.get("x-forwarded-host") ?? h.get("host");
  if (!host) return null;
  try {
    if (new URL(origin).host === host) return null;
  } catch {
    // Malformed Origin header — fall through and reject.
  }
  return { status: 403, data: { message: "Cross-origin request rejected" } };
}

/**
 * Log in against the NestJS API and return the response WITHOUT setting any
 * cookies. The caller must validate the payload (e.g. role === "ADMIN") and
 * then call setSession() itself — this keeps non-admin credentials from ever
 * receiving admin-origin session cookies.
 */
export async function loginToApi(
  email: string,
  password: string,
): Promise<ApiResult> {
  const rejected = crossOriginRejection();
  if (rejected) return rejected;
  try {
    const res = await fetch(apiUrl("/auth/login"), {
      method: "POST",
      headers: withForwardedFor(
        new Headers({ "Content-Type": "application/json" }),
      ),
      body: JSON.stringify({ email, password }),
      cache: "no-store",
    });
    return { status: res.status, data: await parse(res) };
  } catch (e) {
    console.error("[stayna-admin] login fetch failed:", e);
    return UNREACHABLE;
  }
}

/**
 * Best-effort server-side logout, then clear cookies. If the short-lived
 * access cookie has already lapsed, refresh first so the backend can revoke
 * the 30-day refresh token instead of leaving it alive server-side. Cookies
 * are always cleared regardless of what the API says.
 */
export async function logoutFromApi(): Promise<ApiResult> {
  const rejected = crossOriginRejection();
  if (rejected) return rejected;
  let token = cookies().get(ACCESS_COOKIE)?.value;
  if (!token) token = (await tryRefresh()) ?? undefined;
  if (token) {
    await fetch(apiUrl("/auth/logout"), {
      method: "POST",
      headers: withForwardedFor(
        new Headers({ Authorization: `Bearer ${token}` }),
      ),
      cache: "no-store",
    }).catch(() => undefined);
  }
  clearSession();
  return { status: 200, data: { ok: true } };
}

/**
 * Proxy an authenticated request to the API using the access cookie. On 401,
 * transparently refresh once (rotating the cookies) and retry. Only call from
 * route handlers / server actions (it may write cookies).
 */
export async function apiFetch(
  path: string,
  init: RequestInit = {},
): Promise<ApiResult> {
  const method = (init.method ?? "GET").toUpperCase();
  if (method !== "GET" && method !== "HEAD") {
    const rejected = crossOriginRejection();
    if (rejected) return rejected;
  }
  apiBase(); // Throws early in prod when API_BASE_URL is missing.
  // Absolute session cap: past 12 h from login, refuse to proxy (and drop the
  // cookies) even if a token cookie is technically still alive. Missing marker
  // (pre-cap sessions, cleared cookies) counts as expired — the client's 401
  // handling sends the admin back to /login.
  if (sessionCapExceeded(cookies().get(SESSION_START_COOKIE)?.value)) {
    clearSession();
    return {
      status: 401,
      data: { message: "Your session has expired. Please sign in again." },
    };
  }
  try {
    const access = cookies().get(ACCESS_COOKIE)?.value;
    let res = await doFetch(path, init, access);
    if (res.status === 401) {
      const refreshed = await tryRefresh();
      if (refreshed) res = await doFetch(path, init, refreshed);
    }
    return { status: res.status, data: await parse(res) };
  } catch (e) {
    console.error(`[stayna-admin] proxy fetch failed (${path}):`, e);
    return UNREACHABLE;
  }
}

async function doFetch(path: string, init: RequestInit, token?: string) {
  const headers = withForwardedFor(new Headers(init.headers));
  if (token) headers.set("Authorization", `Bearer ${token}`);
  if (init.body && !headers.has("Content-Type")) {
    headers.set("Content-Type", "application/json");
  }
  return fetch(apiUrl(path), { ...init, headers, cache: "no-store" });
}

async function tryRefresh(): Promise<string | null> {
  const refresh = cookies().get(REFRESH_COOKIE)?.value;
  if (!refresh) return null;
  let res: Response;
  try {
    res = await fetch(apiUrl("/auth/refresh"), {
      method: "POST",
      headers: withForwardedFor(
        new Headers({ "Content-Type": "application/json" }),
      ),
      body: JSON.stringify({ refreshToken: refresh }),
      cache: "no-store",
    });
  } catch (e) {
    // Network error (API down / restarting): keep the cookies so the session
    // survives; the original request will surface its 401.
    console.error("[stayna-admin] refresh fetch failed:", e);
    return null;
  }
  if (res.status === 401 || res.status === 403) {
    // The refresh token is definitively invalid — end the session.
    clearSession();
    return null;
  }
  if (!res.ok) {
    // Transient failure (e.g. 5xx while the API restarts): keep the cookies
    // so the next request can try again.
    return null;
  }
  const data = (await res.json()) as { accessToken: string; refreshToken: string };
  setSession(data.accessToken, data.refreshToken);
  return data.accessToken;
}

async function parse(res: Response): Promise<unknown> {
  return (res.headers.get("content-type") ?? "").includes("application/json")
    ? res.json()
    : null;
}
