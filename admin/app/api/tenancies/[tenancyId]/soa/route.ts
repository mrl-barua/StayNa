import { NextRequest, NextResponse } from "next/server";
import { apiFetch } from "@/lib/api";

export async function GET(
  req: NextRequest,
  { params }: { params: { tenancyId: string } },
) {
  const sp = req.nextUrl.searchParams;
  const qs = sp.toString();
  const { status, data } = await apiFetch(
    `/admin/tenancies/${params.tenancyId}/soa${qs ? `?${qs}` : ""}`,
  );
  return NextResponse.json(data, { status });
}
