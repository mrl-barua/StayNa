import { NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

export async function GET(
  _req: Request,
  { params }: { params: { id: string } },
) {
  const { status, data } = await apiFetch(`/admin/owners/${params.id}/detail`);
  return NextResponse.json(data, { status });
}
