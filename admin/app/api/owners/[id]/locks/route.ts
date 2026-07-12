import { NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

/**
 * An owner's houses/rooms lock state + occupancy, plus tier-cap context —
 * feeds the owner-detail "Locks & caps" section.
 */
export async function GET(
  _req: Request,
  { params }: { params: { id: string } },
) {
  const { status, data } = await apiFetch(`/admin/owners/${params.id}/locks`);
  return NextResponse.json(data, { status });
}
