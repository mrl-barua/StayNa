import { NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

/** Mark a waitlist lead handled (idempotent on the backend). */
export async function POST(
  _req: Request,
  { params }: { params: { id: string } },
) {
  const { status, data } = await apiFetch(
    `/admin/waitlist/${params.id}/handle`,
    { method: "POST" },
  );
  return NextResponse.json(data, { status });
}
