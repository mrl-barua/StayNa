import { NextRequest, NextResponse } from "next/server";
import { loginToApi } from "@/lib/api";

export async function POST(req: NextRequest) {
  const { email, password } = (await req.json()) as {
    email?: string;
    password?: string;
  };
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
  const role = (data as { user?: { role?: string } })?.user?.role;
  if (role !== "ADMIN") {
    return NextResponse.json(
      { message: "This account is not an administrator" },
      { status: 403 },
    );
  }
  return NextResponse.json({ ok: true });
}
