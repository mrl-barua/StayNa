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
  // Protect everything except Next internals, the auth API, and static assets.
  matcher: ["/((?!api/auth|_next/static|_next/image|favicon.ico|stayna-logo.png).*)"],
};
