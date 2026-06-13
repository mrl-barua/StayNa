// Shared between the edge middleware and the server-side BFF. Kept free of
// next/headers so it can be imported in middleware without pulling server-only
// APIs into the edge bundle.
export const ACCESS_COOKIE = "stayna_admin_access";
export const REFRESH_COOKIE = "stayna_admin_refresh";
