import { NextRequest, NextResponse } from "next/server";
import { ACCESS_COOKIE, REFRESH_COOKIE } from "@/lib/constants";

// Gate pages on the presence of a session cookie. Logged-out users go to
// /login; logged-in users never see /login. (Real authorization is enforced
// by the API's ADMIN guard on every request.)
export function middleware(req: NextRequest) {
  const { pathname } = req.nextUrl;
  const hasSession =
    req.cookies.has(ACCESS_COOKIE) || req.cookies.has(REFRESH_COOKIE);

  if (pathname === "/login") {
    if (hasSession) return NextResponse.redirect(new URL("/owners", req.url));
    return NextResponse.next();
  }

  if (!hasSession) {
    return NextResponse.redirect(new URL("/login", req.url));
  }
  return NextResponse.next();
}

export const config = {
  // Protect pages only. /api is excluded entirely: apiFetch already answers
  // with clean 401 JSON when the cookies are gone, whereas an HTML 307 here
  // gives stale tabs "Unexpected token '<'" on their /api/* fetches. The
  // trailing `.*\\..*` skips any file-like path (favicon.ico, logos, …) so
  // new public assets don't need to be enumerated.
  matcher: ["/((?!api|_next/static|_next/image|.*\\..*).*)"],
};
