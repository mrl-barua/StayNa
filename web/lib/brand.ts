/**
 * Single source of truth for StayNa brand values (the Masigla tokens,
 * design-system/MASTER.md). Mirrors app/lib/core/theme/app_colors.dart.
 *
 * Consumed by:
 * - tailwind.config.ts (color tokens)
 * - app/layout.tsx (CSS variables for globals.css focus ring / selection, theme color)
 * - app/opengraph-image.tsx (OG card colors)
 * - app/manifest.ts, app/robots.ts, app/sitemap.ts (site URL, manifest colors)
 */
export const brand = {
  ground: "#F1F1EF", // page canvas
  surface: "#FFFFFF", // cards / controls at rest
  sunk: "#E4E4E0", // tracks, placeholders
  ink: "#111114", // text, ink sections, second buttons
  inkRaised: "#26262B", // a surface on an ink field
  muted: "#4A4A52", // secondary text, on ground / surface only

  accent: "#0762EB", // the one accent: one button per section, focus edge
  accentDeep: "#0552C6", // hover / pressed
  tint: "#D6E6FF", // ::selection

  butter: "#FFD84D", // money owed; the butter section and footer

  // Status chips: text on its own background.
  paid: { DEFAULT: "#0B5A33", bg: "#D5F2E0" },
  partial: { DEFAULT: "#6B4200", bg: "#FFEDB3" },
  overdue: { DEFAULT: "#96200F", bg: "#FFDCD3" },
  neutral: { DEFAULT: "#3F3F46", bg: "#E4E4E0" },
  info: { DEFAULT: "#0A3F9E", bg: "#D6E6FF" },
} as const;

/** Canonical site origin (no trailing slash). */
export const SITE_URL = (
  process.env.NEXT_PUBLIC_SITE_URL ?? "https://stayna.app"
).replace(/\/$/, "");
