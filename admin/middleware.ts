import { NextRequest, NextResponse } from "next/server";
import {
  ACCESS_COOKIE,
  REFRESH_COOKIE,
  SESSION_START_COOKIE,
  sessionCapExceeded,
} from "@/lib/constants";

// Gate pages on the presence of a session cookie. Logged-out users go to
// /login; logged-in users never see /login. (Real authorization is enforced
// by the API's ADMIN guard on every request.) A session past the absolute
// 12 h cap (SESSION_MAX_AGE_S) counts as logged out even if a token cookie
// is still alive — apiFetch enforces the same cap for /api/*.
export function middleware(req: NextRequest) {
  const { pathname } = req.nextUrl;
  const hasTokens =
    req.cookies.has(ACCESS_COOKIE) || req.cookies.has(REFRESH_COOKIE);
  const capped = sessionCapExceeded(
    req.cookies.get(SESSION_START_COOKIE)?.value,
  );
  const hasSession = hasTokens && !capped;

  if (pathname === "/login") {
    if (hasSession) return NextResponse.redirect(new URL("/owners", req.url));
    return withoutStaleCookies(NextResponse.next(), hasTokens && capped);
  }

  if (!hasSession) {
    return withoutStaleCookies(
      NextResponse.redirect(new URL("/login", req.url)),
      hasTokens && capped,
    );
  }
  return NextResponse.next();
}

/** When the cap lapsed with token cookies left behind, expire them in passing. */
function withoutStaleCookies(res: NextResponse, stale: boolean): NextResponse {
  if (!stale) return res;
  const opts = {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax" as const,
    path: "/",
    maxAge: 0,
  };
  for (const name of [ACCESS_COOKIE, REFRESH_COOKIE, SESSION_START_COOKIE]) {
    res.cookies.set(name, "", opts);
  }
  return res;
}

export const config = {
  // Protect pages only. /api is excluded entirely: apiFetch already answers
  // with clean 401 JSON when the cookies are gone, whereas an HTML 307 here
  // gives stale tabs "Unexpected token '<'" on their /api/* fetches. The
  // trailing `.*\\..*` skips any file-like path (favicon.ico, logos, …) so
  // new public assets don't need to be enumerated.
  matcher: ["/((?!api|_next/static|_next/image|.*\\..*).*)"],
};
