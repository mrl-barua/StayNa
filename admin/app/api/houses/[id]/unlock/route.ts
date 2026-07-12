import { NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

/**
 * Admin explicit unlock of one house (cap-gated on the backend). apiFetch
 * applies the cross-origin rejection to this POST before proxying.
 */
export async function POST(
  _req: Request,
  { params }: { params: { id: string } },
) {
  const { status, data } = await apiFetch(
    `/admin/houses/${params.id}/unlock`,
    { method: "POST" },
  );
  return NextResponse.json(data, { status });
}
