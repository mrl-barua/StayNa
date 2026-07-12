import { NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

/**
 * Admin explicit unlock of one room (cap-gated on the backend; the house must
 * already be unlocked). apiFetch applies the cross-origin rejection to this
 * POST before proxying.
 */
export async function POST(
  _req: Request,
  { params }: { params: { id: string } },
) {
  const { status, data } = await apiFetch(
    `/admin/rooms/${params.id}/unlock`,
    { method: "POST" },
  );
  return NextResponse.json(data, { status });
}
