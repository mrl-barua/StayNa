import { NextResponse } from "next/server";
import { logoutFromApi } from "@/lib/api";

export async function POST() {
  const { status, data } = await logoutFromApi();
  return NextResponse.json(data, { status });
}
