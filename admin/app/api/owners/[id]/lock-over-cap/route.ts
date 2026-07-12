import { NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

/**
 * Bulk "lock all over-cap": runs the vacant-only over-cap lock for this
 * owner at their current tier. Idempotent-friendly — nothing over cap
 * returns a zero-counts summary, not an error. apiFetch applies the
 * cross-origin rejection to this POST before proxying.
 */
export async function POST(
  _req: Request,
  { params }: { params: { id: string } },
) {
  const { status, data } = await apiFetch(
    `/admin/owners/${params.id}/lock-over-cap`,
    { method: "POST" },
  );
  return NextResponse.json(data, { status });
}
