import { NextRequest, NextResponse } from "next/server";
import { clearSession, loginToApi, startSession } from "@/lib/api";

export async function POST(req: NextRequest) {
  let body: { email?: string; password?: string };
  try {
    body = (await req.json()) as { email?: string; password?: string };
  } catch {
    return NextResponse.json(
      { message: "Invalid request body" },
      { status: 400 },
    );
  }
  const { email, password } = body;
  if (!email || !password) {
    return NextResponse.json(
      { message: "Email and password are required" },
      { status: 400 },
    );
  }
  const { status, data } = await loginToApi(email, password);
  if (status >= 400) {
    return NextResponse.json(data ?? { message: "Login failed" }, { status });
  }
  const payload = (data ?? {}) as {
    accessToken?: string;
    refreshToken?: string;
    user?: { role?: string };
  };
  if (payload.user?.role !== "ADMIN") {
    // Belt-and-braces: make sure a non-admin credential never leaves
    // admin-origin session cookies behind.
    clearSession();
    return NextResponse.json(
      { message: "This account is not an administrator" },
      { status: 403 },
    );
  }
  if (!payload.accessToken || !payload.refreshToken) {
    return NextResponse.json({ message: "Login failed" }, { status: 502 });
  }
  // Only now — after the role check — establish the session cookies (and the
  // session-start marker the absolute cap is measured from).
  startSession(payload.accessToken, payload.refreshToken);
  return NextResponse.json({ ok: true });
}
