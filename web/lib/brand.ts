/**
 * Single source of truth for StayNa brand values.
 *
 * Consumed by:
 * - tailwind.config.ts (color tokens)
 * - app/layout.tsx (CSS variables for globals.css focus ring / selection, theme color)
 * - app/opengraph-image.tsx (OG card colors)
 * - app/manifest.ts, app/robots.ts, app/sitemap.ts (site URL, manifest colors)
 *
 * A future rebrand (e.g. blue → teal) should only need to touch this file.
 */
export const brand = {
  // Neutrals — mirror the app's default theme (app/lib/core/theme/app_colors.dart).
  sand: "#FAFAFA", // page canvas
  surface: "#FFFFFF", // cards / crisp surfaces
  ink: "#111111", // primary text
  inkSoft: "#737373", // secondary text — 4.5:1+ on sand and surface (AA)
  inkFaint: "#A8A8A8", // decorative captions ONLY (mockup meta, icons) — below AA
  line: "#DBDBDB", // hairline borders

  // Accent blues.
  accent: "#0095F6", // brand accent — decorative fills, dots, icons, logotype
  accentPressed: "#1774C6", // AA blue — text links, filled button surfaces (4.6:1 vs sand)
  accentDeep: "#115E9C", // hover / pressed state for filled accent surfaces
  tint: "#E6F4FE", // tinted backgrounds, badges, ::selection
} as const;

/** Canonical site origin (no trailing slash). */
export const SITE_URL = (
  process.env.NEXT_PUBLIC_SITE_URL ?? "https://stayna.app"
).replace(/\/$/, "");
