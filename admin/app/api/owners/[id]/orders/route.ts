import { NextRequest, NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

/**
 * Read-only ordering visibility (support/oversight): an owner's orders
 * across all their houses, cursor-paginated with status counts. Query
 * params (`status`, `cursor`, `limit`) pass straight through to the API.
 */
export async function GET(
  req: NextRequest,
  { params }: { params: { id: string } },
) {
  const qs = req.nextUrl.searchParams.toString();
  const { status, data } = await apiFetch(
    `/admin/owners/${params.id}/orders${qs ? `?${qs}` : ""}`,
  );
  return NextResponse.json(data, { status });
}
