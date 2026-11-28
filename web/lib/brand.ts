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
  // Masigla tokens. Mirror the app (app/lib/core/theme/app_colors.dart).
  sand: "#F1F1EF", // ground: page canvas
  surface: "#FFFFFF", // cards / controls at rest
  sunk: "#E4E4E0", // tracks, placeholders
  ink: "#111114", // text, ink sections, secondary buttons
  inkRaised: "#26262B", // a surface on an ink field
  inkSoft: "#4A4A52", // muted: secondary text only
  inkFaint: "#4A4A52", // legacy alias of muted (the old below-AA grey is gone)
  line: "#E4E4E0", // legacy hairline name, now the sunk tone

  accent: "#0762EB", // the one accent: one button per section, focus edge
  accentPressed: "#0762EB", // AA on ground and surface as-is
  accentDeep: "#0552C6", // hover / pressed
  tint: "#D6E6FF", // info tint, ::selection

  butter: "#FFD84D", // money owed; the butter section and footer
} as const;

/** Canonical site origin (no trailing slash). */
export const SITE_URL = (
  process.env.NEXT_PUBLIC_SITE_URL ?? "https://stayna.app"
).replace(/\/$/, "");
