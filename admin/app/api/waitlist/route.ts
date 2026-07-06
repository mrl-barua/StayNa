import { NextRequest, NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

/** List access requests (waitlist leads); passes status/page/limit through. */
export async function GET(req: NextRequest) {
  const qs = req.nextUrl.searchParams.toString();
  const { status, data } = await apiFetch(`/admin/waitlist${qs ? `?${qs}` : ""}`);
  return NextResponse.json(data, { status });
}
