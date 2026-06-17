import type { Config } from "tailwindcss";

/* StayNa landing — Japandi warm-minimalism.
   Named tokens (not the admin's HSL var system) — this page has its own
   warm identity, distinct from the app's IG-blue theme. */
const config: Config = {
  content: ["./app/**/*.{ts,tsx}", "./components/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        sand: "#F7F3EC", // page canvas (warm off-white)
        surface: "#FBF8F2", // cards
        paper: "#FFFFFF", // crisp surfaces (mockup screens)
        ink: {
          DEFAULT: "#1C1A17", // headings / body
          soft: "#6B6357", // secondary text
          faint: "#9A9081", // captions / meta
        },
        clay: {
          DEFAULT: "#B25C3B", // the one accent
          press: "#9A4E31", // hover / pressed
          tint: "#EFE3DA", // accent-tinted backgrounds, badges
        },
        line: "#E4DBCE", // hairline borders / dividers
        // Muted, earthy status hues — used only inside the recreated app UI.
        sage: "#5C7A52", // paid / accepted / resolved
        terracotta: "#B4502E", // overdue / rejected
        ochre: "#9A7B2E", // partial / pending
      },
      fontFamily: {
        serif: ["var(--font-fraunces)", "Georgia", "Cambria", "serif"],
        sans: ["var(--font-inter)", "system-ui", "-apple-system", "Segoe UI", "sans-serif"],
      },
      fontSize: {
        // fluid display sizes for headlines
        display: ["clamp(2.75rem, 6vw, 4.75rem)", { lineHeight: "1.02", letterSpacing: "-0.025em" }],
        "display-sm": ["clamp(2rem, 4.2vw, 3.25rem)", { lineHeight: "1.06", letterSpacing: "-0.02em" }],
      },
      borderRadius: {
        xl: "0.875rem",
        "2xl": "1.25rem",
        "3xl": "1.75rem",
      },
      boxShadow: {
        soft: "0 1px 2px rgba(28,26,23,0.04), 0 10px 28px -16px rgba(28,26,23,0.20)",
        lift: "0 2px 6px rgba(28,26,23,0.05), 0 28px 64px -28px rgba(28,26,23,0.28)",
        frame: "0 36px 90px -36px rgba(28,26,23,0.42)",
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
