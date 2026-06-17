import type { Config } from "tailwindcss";

/* StayNa landing — colors synced to the app's DEFAULT theme
   (app/lib/core/theme/app_colors.dart): IG-blue accent + flat neutrals.
   Token names (sand/ink/clay/…) are kept to avoid component churn; their
   values mirror the app palette. Typography stays Fraunces + Inter. */
const config: Config = {
  content: ["./app/**/*.{ts,tsx}", "./components/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        // Synced to the app's DEFAULT theme (app/lib/core/theme/app_colors.dart).
        // Token names are kept to avoid component churn; values mirror the app.
        sand: "#FAFAFA", // background — page canvas
        surface: "#FFFFFF", // surface — cards
        paper: "#FFFFFF", // crisp surfaces (mockup screens)
        ink: {
          DEFAULT: "#111111", // textPrimary — headings / body
          soft: "#737373", // textSecondary
          faint: "#A8A8A8", // captions / meta (lighter neutral; no exact app token)
        },
        clay: {
          DEFAULT: "#0095F6", // accent
          press: "#1877C9", // accentPressed — hover / pressed
          tint: "#E6F4FE", // accent tint — tinted backgrounds, badges
        },
        line: "#DBDBDB", // divider — hairline borders
        // Semantic status hues (mirror the app's success / danger / warning).
        sage: "#1B873F", // success — paid / accepted / resolved
        terracotta: "#DC2626", // danger — overdue / rejected
        ochre: "#B45309", // warning — partial / pending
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
