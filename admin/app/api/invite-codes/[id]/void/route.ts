import { NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

/**
 * Void an unused invite code (expires it now; audited on the backend). The
 * backend answers 409 when the code has already been used — a used code is
 * bound to a real account and can't be yanked back. apiFetch applies the
 * cross-origin rejection to this POST before proxying.
 */
export async function POST(
  _req: Request,
  { params }: { params: { id: string } },
) {
  const { status, data } = await apiFetch(
    `/admin/invite-codes/${params.id}/void`,
    { method: "POST" },
  );
  return NextResponse.json(data, { status });
}
