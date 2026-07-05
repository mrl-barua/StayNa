import { cookies } from "next/headers";
import { ACCESS_COOKIE, REFRESH_COOKIE } from "@/lib/constants";

const API = process.env.API_BASE_URL ?? "http://127.0.0.1:3001";

if (!process.env.API_BASE_URL) {
  console.warn(
    "[stayna-admin] API_BASE_URL is not set — falling back to http://127.0.0.1:3001. " +
      "Set it in the Vercel project env (e.g. https://stayna.devmarl.tech) and redeploy.",
  );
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

export function setSession(access: string, refresh: string) {
  const jar = cookies();
  jar.set(ACCESS_COOKIE, access, { ...baseCookie, maxAge: 60 * 15 });
  jar.set(REFRESH_COOKIE, refresh, { ...baseCookie, maxAge: 60 * 60 * 24 * 30 });
}

export function clearSession() {
  const jar = cookies();
  jar.delete(ACCESS_COOKIE);
  jar.delete(REFRESH_COOKIE);
}

type ApiResult = { status: number; data: unknown };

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
  try {
    const res = await fetch(`${API}/auth/login`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email, password }),
      cache: "no-store",
    });
    return { status: res.status, data: await parse(res) };
  } catch (e) {
    console.error("[stayna-admin] login fetch failed:", e);
    return UNREACHABLE;
  }
}

/** Best-effort server-side logout, then clear cookies. */
export async function logoutFromApi() {
  const token = cookies().get(ACCESS_COOKIE)?.value;
  if (token) {
    await fetch(`${API}/auth/logout`, {
      method: "POST",
      headers: { Authorization: `Bearer ${token}` },
      cache: "no-store",
    }).catch(() => undefined);
  }
  clearSession();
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
  const headers = new Headers(init.headers);
  if (token) headers.set("Authorization", `Bearer ${token}`);
  if (init.body && !headers.has("Content-Type")) {
    headers.set("Content-Type", "application/json");
  }
  return fetch(`${API}${path}`, { ...init, headers, cache: "no-store" });
}

async function tryRefresh(): Promise<string | null> {
  const refresh = cookies().get(REFRESH_COOKIE)?.value;
  if (!refresh) return null;
  let res: Response;
  try {
    res = await fetch(`${API}/auth/refresh`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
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
