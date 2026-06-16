import { NextRequest, NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

export async function PATCH(
  req: NextRequest,
  { params }: { params: { id: string } },
) {
  const body = await req.text();
  const { status, data } = await apiFetch(
    `/admin/owners/${params.id}/subscription`,
    { method: "PATCH", body },
  );
  return NextResponse.json(data, { status });
}
