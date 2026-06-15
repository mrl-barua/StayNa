import { NextRequest, NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

export async function GET(req: NextRequest) {
  const status = req.nextUrl.searchParams.get("status");
  const qs = status ? `?status=${encodeURIComponent(status)}` : "";
  const res = await apiFetch(`/admin/upgrade-requests${qs}`);
  return NextResponse.json(res.data, { status: res.status });
}
