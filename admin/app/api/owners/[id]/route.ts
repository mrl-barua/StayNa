import { NextRequest, NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

/** Edit an owner's profile ({ name?, email?, phone? }); 409 on email conflict. */
export async function PATCH(
  req: NextRequest,
  { params }: { params: { id: string } },
) {
  const body = await req.text();
  const { status, data } = await apiFetch(`/admin/owners/${params.id}`, {
    method: "PATCH",
    body,
  });
  return NextResponse.json(data, { status });
}
