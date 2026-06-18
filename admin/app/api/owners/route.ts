import { NextRequest, NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

export async function GET(req: NextRequest) {
  const qs = req.nextUrl.searchParams.toString();
  const { status, data } = await apiFetch(
    `/admin/owners${qs ? `?${qs}` : ""}`,
  );
  return NextResponse.json(data, { status });
}

export async function POST(req: NextRequest) {
  const body = await req.text();
  const { status, data } = await apiFetch("/admin/owners", {
    method: "POST",
    body,
  });
  return NextResponse.json(data, { status });
}
