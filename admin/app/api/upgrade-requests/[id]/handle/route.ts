import { NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

export async function POST(
  _req: Request,
  { params }: { params: { id: string } },
) {
  const { status, data } = await apiFetch(
    `/admin/upgrade-requests/${params.id}/handle`,
    { method: "POST" },
  );
  return NextResponse.json(data, { status });
}
