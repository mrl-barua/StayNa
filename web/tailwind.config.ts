import type { Config } from "tailwindcss";
import { brand } from "./lib/brand";

/* StayNa landing. Masigla tokens, values in lib/brand.ts (mirrors the app).
   The older token names (sand/clay/line/serif) remain as aliases so
   components can move over one at a time. */
const config: Config = {
  content: ["./app/**/*.{ts,tsx}", "./components/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        // Values come from lib/brand.ts — the single source for a future rebrand.
        // Token names are kept to avoid component churn; values mirror the app.
        sand: brand.sand, // background — page canvas
        surface: brand.surface, // surface — cards
        paper: brand.surface, // crisp surfaces (mockup screens)
        ink: {
          DEFAULT: brand.ink, // textPrimary — headings / body
          soft: brand.inkSoft, // textSecondary — AA (4.5:1+) on sand/surface
          faint: brand.inkFaint, // DECORATIVE only (mockup meta/icons) — below AA
        },
        clay: {
          DEFAULT: brand.accent, // accent — decorative fills, icons, logotype
          press: brand.accentPressed, // AA blue — text links + filled button surfaces
          deep: brand.accentDeep, // hover / pressed for filled accent surfaces
          tint: brand.tint, // accent tint — tinted backgrounds, badges
        },
        line: brand.line, // legacy hairline name, now the sunk tone
        sunk: brand.sunk,
        butter: brand.butter,
        "ink-raised": brand.inkRaised,
        // Semantic status hues (mirror the app's success / danger / warning).
        sage: "#0B5A33", // paid fg
        terracotta: "#96200F", // overdue fg
        ochre: "#6B4200", // partial fg
        // Status chips: text-paid on bg-paid-bg, and so on.
        paid: { DEFAULT: "#0B5A33", bg: "#D5F2E0" },
        partial: { DEFAULT: "#6B4200", bg: "#FFEDB3" },
        overdue: { DEFAULT: "#96200F", bg: "#FFDCD3" },
        neutral: { DEFAULT: "#3F3F46", bg: "#E4E4E0" },
        info: { DEFAULT: "#0A3F9E", bg: "#D6E6FF" },
      },
      fontFamily: {
        // Bricolage follows DM Sans because DM Sans has no peso glyph.
        sans: ["var(--font-dm-sans)", "var(--font-bricolage)", "system-ui", "sans-serif"],
        display: ["var(--font-bricolage)", "system-ui", "sans-serif"],
        serif: ["var(--font-bricolage)", "system-ui", "sans-serif"], // legacy alias of display
      },
      fontSize: {
        // fluid display sizes for headlines
        display: ["clamp(2.75rem, 6vw, 4.75rem)", { lineHeight: "0.95", letterSpacing: "-0.03em" }],
        "display-sm": ["clamp(2.125rem, 4.2vw, 3.5rem)", { lineHeight: "0.95", letterSpacing: "-0.03em" }],
      },
      borderRadius: {
        xl: "0.875rem",
        "2xl": "1.25rem",
        "3xl": "1.75rem",
      },
      boxShadow: {
        soft: "0 1px 2px rgba(17,17,17,0.04), 0 10px 28px -16px rgba(17,17,17,0.20)",
        lift: "0 2px 6px rgba(17,17,17,0.05), 0 28px 64px -28px rgba(17,17,17,0.28)",
        frame: "0 36px 90px -36px rgba(17,17,17,0.42)",
      },
      keyframes: {
        "accordion-down": {
          from: { height: "0" },
          to: { height: "var(--radix-accordion-content-height)" },
        },
        "accordion-up": {
          from: { height: "var(--radix-accordion-content-height)" },
          to: { height: "0" },
        },
        float: {
          "0%, 100%": { transform: "translateY(0)" },
          "50%": { transform: "translateY(-10px)" },
        },
      },
      animation: {
        "accordion-down": "accordion-down 0.24s ease-out",
        "accordion-up": "accordion-up 0.2s ease-in",
        float: "float 7s ease-in-out infinite",
      },
    },
  },
  plugins: [require("tailwindcss-animate")],
};

export default config;
