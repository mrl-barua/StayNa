/**
 * Unit tests for the BFF proxy's auth-critical paths in `lib/api.ts`:
 * the 401 → refresh → retry flow, when a failed refresh may (and may not)
 * end the session, the absolute 12 h session cap, and the CSRF origin check.
 *
 * `next/headers` is mocked with a tiny in-memory cookie jar; `fetch` is
 * stubbed per test. No Next.js runtime is involved.
 */
import { afterAll, beforeEach, describe, expect, it, vi } from "vitest";

// In-memory stand-ins for the request's cookie jar and headers. lib/api.ts
// calls cookies()/headers() per operation, so mutating these between tests
// is enough — no module re-import needed.
const jar = new Map<string, string>();
let requestHeaders = new Headers();

vi.mock("next/headers", () => ({
  cookies: () => ({
    get: (name: string) =>
      jar.has(name) ? { name, value: jar.get(name)! } : undefined,
    set: (name: string, value: string, opts?: { maxAge?: number }) => {
      // clearSession() expires cookies via set(..., { maxAge: 0 }).
      if (opts?.maxAge === 0) jar.delete(name);
      else jar.set(name, value);
    },
  }),
  headers: () => requestHeaders,
}));

// Set before lib/api.ts is imported so apiBase() has a deterministic value.
vi.hoisted(() => {
  process.env.API_BASE_URL = "http://api.test";
});

import { apiFetch } from "@/lib/api";
import {
  ACCESS_COOKIE,
  REFRESH_COOKIE,
  SESSION_MAX_AGE_S,
  SESSION_START_COOKIE,
  sessionCapExceeded,
} from "@/lib/constants";

const fetchMock = vi.fn<typeof fetch>();
vi.stubGlobal("fetch", fetchMock);

// lib/api.ts logs expected failures (network errors etc.) — keep test output clean.
const consoleError = vi
  .spyOn(console, "error")
  .mockImplementation(() => undefined);
afterAll(() => consoleError.mockRestore());

function jsonRes(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

/** Seed a live session started `ageMs` ago. */
function seedSession(ageMs = 0) {
  jar.set(ACCESS_COOKIE, "old-access");
  jar.set(REFRESH_COOKIE, "old-refresh");
  jar.set(SESSION_START_COOKIE, String(Date.now() - ageMs));
}

beforeEach(() => {
  jar.clear();
  requestHeaders = new Headers();
  fetchMock.mockReset();
  seedSession();
});

describe("apiFetch", () => {
  it("proxies a successful response with the access cookie as bearer token", async () => {
    fetchMock.mockResolvedValueOnce(jsonRes(200, { hello: "world" }));

    const result = await apiFetch("/admin/stats");

    expect(result).toEqual({ status: 200, data: { hello: "world" } });
    expect(fetchMock).toHaveBeenCalledTimes(1);
    const [url, init] = fetchMock.mock.calls[0]!;
    expect(url).toBe("http://api.test/v1/admin/stats");
    expect(new Headers(init?.headers).get("authorization")).toBe(
      "Bearer old-access",
    );
  });

  it("on 401 refreshes once, rotates the cookies, and retries with the new token", async () => {
    fetchMock
      .mockResolvedValueOnce(jsonRes(401, { message: "jwt expired" }))
      .mockResolvedValueOnce(
        jsonRes(200, { accessToken: "new-access", refreshToken: "new-refresh" }),
      )
      .mockResolvedValueOnce(jsonRes(200, { ok: true }));

    const result = await apiFetch("/admin/owners");

    expect(result).toEqual({ status: 200, data: { ok: true } });
    expect(fetchMock).toHaveBeenCalledTimes(3);

    // The refresh call carried the old refresh token…
    const [refreshUrl, refreshInit] = fetchMock.mock.calls[1]!;
    expect(refreshUrl).toBe("http://api.test/v1/auth/refresh");
    expect(JSON.parse(String(refreshInit?.body))).toEqual({
      refreshToken: "old-refresh",
    });

    // …the retry used the fresh access token, and the jar was rotated.
    const [, retryInit] = fetchMock.mock.calls[2]!;
    expect(new Headers(retryInit?.headers).get("authorization")).toBe(
      "Bearer new-access",
    );
    expect(jar.get(ACCESS_COOKIE)).toBe("new-access");
    expect(jar.get(REFRESH_COOKIE)).toBe("new-refresh");
  });

  it.each([401, 403])(
    "refresh answering %i definitively ends the session (cookies cleared)",
    async (refreshStatus) => {
      fetchMock
        .mockResolvedValueOnce(jsonRes(401, { message: "jwt expired" }))
        .mockResolvedValueOnce(jsonRes(refreshStatus, { message: "invalid" }));

      const result = await apiFetch("/admin/owners");

      expect(result.status).toBe(401);
      expect(fetchMock).toHaveBeenCalledTimes(2); // no retry without a token
      expect(jar.has(ACCESS_COOKIE)).toBe(false);
      expect(jar.has(REFRESH_COOKIE)).toBe(false);
      expect(jar.has(SESSION_START_COOKIE)).toBe(false);
    },
  );

  it("refresh 5xx (transient outage) keeps the cookies so the session survives", async () => {
    fetchMock
      .mockResolvedValueOnce(jsonRes(401, { message: "jwt expired" }))
      .mockResolvedValueOnce(jsonRes(503, { message: "restarting" }));

    const result = await apiFetch("/admin/owners");

    expect(result.status).toBe(401); // the original 401 surfaces
    expect(jar.get(REFRESH_COOKIE)).toBe("old-refresh");
    expect(jar.get(ACCESS_COOKIE)).toBe("old-access");
  });

  it("refresh network error keeps the cookies", async () => {
    fetchMock
      .mockResolvedValueOnce(jsonRes(401, { message: "jwt expired" }))
      .mockRejectedValueOnce(new TypeError("fetch failed"));

    const result = await apiFetch("/admin/owners");

    expect(result.status).toBe(401);
    expect(jar.get(REFRESH_COOKIE)).toBe("old-refresh");
  });

  it("network failure of the proxied request itself returns 502", async () => {
    fetchMock.mockRejectedValueOnce(new TypeError("fetch failed"));

    const result = await apiFetch("/admin/owners");

    expect(result.status).toBe(502);
    expect(result.data).toMatchObject({
      message: expect.stringContaining("Cannot reach"),
    });
  });

  it("refuses to proxy past the absolute session cap and drops the cookies", async () => {
    seedSession(SESSION_MAX_AGE_S * 1000 + 1_000); // started 12 h + 1 s ago

    const result = await apiFetch("/admin/owners");

    expect(result.status).toBe(401);
    expect(result.data).toMatchObject({
      message: expect.stringContaining("expired"),
    });
    expect(fetchMock).not.toHaveBeenCalled();
    expect(jar.has(ACCESS_COOKIE)).toBe(false);
    expect(jar.has(REFRESH_COOKIE)).toBe(false);
  });

  it("treats a missing session-start marker as an expired session", async () => {
    jar.delete(SESSION_START_COOKIE);

    const result = await apiFetch("/admin/owners");

    expect(result.status).toBe(401);
    expect(fetchMock).not.toHaveBeenCalled();
    expect(jar.has(ACCESS_COOKIE)).toBe(false);
  });

  it("rejects cross-origin mutations before proxying (CSRF second layer)", async () => {
    requestHeaders = new Headers({
      origin: "https://evil.example",
      host: "admin.stayna.test",
    });

    const result = await apiFetch("/admin/owners", { method: "POST" });

    expect(result.status).toBe(403);
    expect(fetchMock).not.toHaveBeenCalled();
    // A same-origin mutation goes through.
    requestHeaders = new Headers({
      origin: "https://admin.stayna.test",
      host: "admin.stayna.test",
    });
    fetchMock.mockResolvedValueOnce(jsonRes(200, { ok: true }));
    await expect(
      apiFetch("/admin/owners", { method: "POST" }),
    ).resolves.toEqual({ status: 200, data: { ok: true } });
  });

  it("does not apply the origin check to GETs", async () => {
    requestHeaders = new Headers({
      origin: "https://evil.example",
      host: "admin.stayna.test",
    });
    fetchMock.mockResolvedValueOnce(jsonRes(200, []));

    const result = await apiFetch("/admin/owners");

    expect(result.status).toBe(200);
  });
});

describe("sessionCapExceeded", () => {
  it("is false for a session inside the cap", () => {
    expect(sessionCapExceeded(String(Date.now()))).toBe(false);
    expect(
      sessionCapExceeded(String(Date.now() - (SESSION_MAX_AGE_S - 60) * 1000)),
    ).toBe(false);
  });

  it("is true past the cap", () => {
    expect(
      sessionCapExceeded(String(Date.now() - (SESSION_MAX_AGE_S + 1) * 1000)),
    ).toBe(true);
  });

  it("is true for a missing or garbage marker", () => {
    expect(sessionCapExceeded(undefined)).toBe(true);
    expect(sessionCapExceeded("")).toBe(true);
    expect(sessionCapExceeded("not-a-number")).toBe(true);
  });
});
