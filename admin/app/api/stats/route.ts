import { NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

// Reads auth cookies via apiFetch — must never be statically prerendered.
export const dynamic = "force-dynamic";

// Platform-wide KPI counters. 404s cleanly while the backend endpoint hasn't
// shipped yet — the dashboard treats that as "no stats" and falls back.
export async function GET() {
  const { status, data } = await apiFetch("/admin/stats");
  return NextResponse.json(data, { status });
}
