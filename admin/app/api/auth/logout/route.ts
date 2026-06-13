import { NextResponse } from "next/server";
import { logoutFromApi } from "@/lib/api";

export async function POST() {
  await logoutFromApi();
  return NextResponse.json({ ok: true });
}
