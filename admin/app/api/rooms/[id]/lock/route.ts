import { NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

/**
 * Admin explicit lock of one room (vacant-only; occupied rooms 409). apiFetch
 * applies the cross-origin rejection to this POST before proxying.
 */
export async function POST(
  _req: Request,
  { params }: { params: { id: string } },
) {
  const { status, data } = await apiFetch(`/admin/rooms/${params.id}/lock`, {
    method: "POST",
  });
  return NextResponse.json(data, { status });
}
