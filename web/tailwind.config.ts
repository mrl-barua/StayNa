import type { Config } from "tailwindcss";
import { brand } from "./lib/brand";

/* StayNa landing. Masigla tokens (design-system/MASTER.md); every colour value
   lives in lib/brand.ts. */
const config: Config = {
  content: ["./app/**/*.{ts,tsx}", "./components/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        ground: brand.ground,
        surface: brand.surface,
        sunk: brand.sunk,
        ink: { DEFAULT: brand.ink, raised: brand.inkRaised },
        muted: brand.muted, // secondary text on ground / surface only
        accent: { DEFAULT: brand.accent, deep: brand.accentDeep },
        butter: brand.butter,
        // Status chips: text-paid on bg-paid-bg, and so on.
        paid: brand.paid,
        partial: brand.partial,
        overdue: brand.overdue,
        neutral: brand.neutral,
        info: brand.info,
      },
      fontFamily: {
        // Bricolage follows DM Sans because DM Sans has no peso glyph.
        sans: ["var(--font-dm-sans)", "var(--font-bricolage)", "system-ui", "sans-serif"],
        display: ["var(--font-bricolage)", "system-ui", "sans-serif"],
      },
      fontSize: {
        // Short page titles. Longer headlines size themselves (components/ui/Headline).
        "display-sm": ["clamp(2.125rem, 4.2vw, 3.5rem)", { lineHeight: "0.95", letterSpacing: "-0.03em" }],
        title: ["1.375rem", { lineHeight: "1.15", letterSpacing: "-0.01em" }],
        small: ["0.8125rem", { lineHeight: "1.4" }],
      },
      letterSpacing: {
        display: "-0.03em",
        hero: "-0.04em", // hero amounts and the wordmark
      },
      borderRadius: {
        "2xl": "1.25rem", // a block nested in a card
        "3xl": "1.75rem", // card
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
      },
      animation: {
        "accordion-down": "accordion-down 0.24s ease-out",
        "accordion-up": "accordion-up 0.2s ease-in",
      },
    },
  },
  plugins: [require("tailwindcss-animate")],
};

export default config;
