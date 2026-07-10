import { NextRequest, NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

/**
 * Support lookup of one invite code by its literal code string. The backend
 * normalizes (trim + upper-case) the same way registration does and answers
 * 404 when no such code exists.
 */
export async function GET(req: NextRequest) {
  const code = req.nextUrl.searchParams.get("code") ?? "";
  const { status, data } = await apiFetch(
    `/admin/invite-codes?code=${encodeURIComponent(code)}`,
  );
  return NextResponse.json(data, { status });
}
