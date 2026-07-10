/**
 * Unit tests for the login route's role gate
 * (`app/api/auth/login/route.ts`): only an ADMIN credential may establish
 * session cookies, and a non-admin login also clears any stale session.
 *
 * `@/lib/api` is mocked so no cookies or network are involved — the route's
 * own branching is what's under test.
 */
import { beforeEach, describe, expect, it, vi } from "vitest";
import { NextRequest } from "next/server";

const mocks = vi.hoisted(() => ({
  loginToApi: vi.fn(),
  startSession: vi.fn(),
  clearSession: vi.fn(),
}));
vi.mock("@/lib/api", () => mocks);

import { POST } from "@/app/api/auth/login/route";

function post(body: string) {
  // Node's fetch (undici) requires `duplex` when a Request has a body;
  // NextRequest's types don't expose it, hence the cast.
  return new NextRequest("http://admin.stayna.test/api/auth/login", {
    method: "POST",
    body,
    duplex: "half",
  } as RequestInit);
}

const credentials = JSON.stringify({ email: "a@b.test", password: "pw" });

beforeEach(() => {
  mocks.loginToApi.mockReset();
  mocks.startSession.mockReset();
  mocks.clearSession.mockReset();
});

describe("POST /api/auth/login", () => {
  it("returns 400 for malformed JSON without calling the API", async () => {
    const res = await POST(post("{not json"));

    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ message: "Invalid request body" });
    expect(mocks.loginToApi).not.toHaveBeenCalled();
    expect(mocks.startSession).not.toHaveBeenCalled();
  });

  it("returns 400 when email or password is missing", async () => {
    const res = await POST(post(JSON.stringify({ email: "a@b.test" })));

    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({
      message: "Email and password are required",
    });
    expect(mocks.loginToApi).not.toHaveBeenCalled();
  });

  it("passes an upstream auth failure through without setting cookies", async () => {
    mocks.loginToApi.mockResolvedValueOnce({
      status: 401,
      data: { message: "Invalid credentials" },
    });

    const res = await POST(post(credentials));

    expect(mocks.loginToApi).toHaveBeenCalledWith("a@b.test", "pw");
    expect(res.status).toBe(401);
    expect(await res.json()).toEqual({ message: "Invalid credentials" });
    expect(mocks.startSession).not.toHaveBeenCalled();
  });

  it("gates non-ADMIN roles: 403, no cookies, stale session cleared", async () => {
    mocks.loginToApi.mockResolvedValueOnce({
      status: 200,
      data: {
        accessToken: "owner-access",
        refreshToken: "owner-refresh",
        user: { role: "OWNER" },
      },
    });

    const res = await POST(post(credentials));

    expect(res.status).toBe(403);
    expect(await res.json()).toEqual({
      message: "This account is not an administrator",
    });
    expect(mocks.startSession).not.toHaveBeenCalled();
    expect(mocks.clearSession).toHaveBeenCalledTimes(1);
  });

  it("gates a payload with no role at all", async () => {
    mocks.loginToApi.mockResolvedValueOnce({
      status: 200,
      data: { accessToken: "a", refreshToken: "r", user: {} },
    });

    const res = await POST(post(credentials));

    expect(res.status).toBe(403);
    expect(mocks.startSession).not.toHaveBeenCalled();
  });

  it("returns 502 when an ADMIN payload is missing tokens", async () => {
    mocks.loginToApi.mockResolvedValueOnce({
      status: 200,
      data: { user: { role: "ADMIN" } },
    });

    const res = await POST(post(credentials));

    expect(res.status).toBe(502);
    expect(mocks.startSession).not.toHaveBeenCalled();
  });

  it("starts a session (cookies + start marker) for an ADMIN login", async () => {
    mocks.loginToApi.mockResolvedValueOnce({
      status: 201,
      data: {
        accessToken: "admin-access",
        refreshToken: "admin-refresh",
        user: { role: "ADMIN" },
      },
    });

    const res = await POST(post(credentials));

    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ ok: true });
    expect(mocks.startSession).toHaveBeenCalledWith(
      "admin-access",
      "admin-refresh",
    );
    expect(mocks.clearSession).not.toHaveBeenCalled();
  });
});
