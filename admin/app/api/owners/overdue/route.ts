import { NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

// Reads auth cookies via apiFetch — must never be statically prerendered.
export const dynamic = "force-dynamic";

export async function GET() {
  const { status, data } = await apiFetch("/admin/owners/overdue");
  return NextResponse.json(data, { status });
}
