import { NextRequest, NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

export async function GET(req: NextRequest) {
  const qs = req.nextUrl.searchParams.toString();
  const { status, data } = await apiFetch(
    `/admin/audit-logs${qs ? `?${qs}` : ""}`,
  );
  return NextResponse.json(data, { status });
}
