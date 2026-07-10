import { NextRequest, NextResponse } from "next/server";
import { apiFetch, startSession } from "@/lib/api";

/**
 * Proxy POST /auth/change-password. The API revokes every refresh token for
 * the account and answers with a fresh login-shaped pair, so on success we
 * re-establish the session cookies from that pair (startSession — the admin
 * just re-proved the password, which restarts the absolute cap) instead of
 * leaking the tokens to the browser.
 */
export async function POST(req: NextRequest) {
  let body: { currentPassword?: string; newPassword?: string };
  try {
    body = (await req.json()) as {
      currentPassword?: string;
      newPassword?: string;
    };
  } catch {
    return NextResponse.json(
      { message: "Invalid request body" },
      { status: 400 },
    );
  }
  const { currentPassword, newPassword } = body;
  if (!currentPassword || !newPassword) {
    return NextResponse.json(
      { message: "Current and new password are required" },
      { status: 400 },
    );
  }
  const { status, data } = await apiFetch("/auth/change-password", {
    method: "POST",
    body: JSON.stringify({ currentPassword, newPassword }),
  });
  if (status >= 400) {
    return NextResponse.json(
      data ?? { message: "Could not change the password" },
      { status },
    );
  }
  const payload = (data ?? {}) as {
    accessToken?: string;
    refreshToken?: string;
  };
  if (!payload.accessToken || !payload.refreshToken) {
    return NextResponse.json(
      { message: "Could not change the password" },
      { status: 502 },
    );
  }
  startSession(payload.accessToken, payload.refreshToken);
  return NextResponse.json({ ok: true });
}
