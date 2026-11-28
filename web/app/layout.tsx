import type { Metadata, Viewport } from "next";
import { Bricolage_Grotesque, DM_Sans } from "next/font/google";
import { Analytics } from "@vercel/analytics/react";
import "./globals.css";
import { Nav } from "@/components/sections/Nav";
import { Footer } from "@/components/sections/Footer";
import { brand, SITE_URL } from "@/lib/brand";

// latin-ext carries the peso glyph.
const bricolage = Bricolage_Grotesque({
  subsets: ["latin", "latin-ext"],
  variable: "--font-bricolage",
  display: "swap",
});

const dmSans = DM_Sans({
  subsets: ["latin", "latin-ext"],
  weight: ["400", "500", "600"],
  variable: "--font-dm-sans",
  display: "swap",
});

const description =
  "StayNa keeps every room, bill, tenant, and peso in one calm app. Automated rent, proof-based payments, and formal Statement-of-Account exports — built for boarding houses in the Philippines.";

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: "StayNa — Boarding-house management, finally calm",
    template: "%s · StayNa",
  },
  description,
  keywords: [
    "boarding house management",
    "bedspace",
    "dorm management",
    "rent collection",
    "Philippines",
    "GCash",
    "Statement of Account",
    "tenant management",
  ],
  alternates: {
    // "./" resolves per-route against metadataBase, so every page gets its own
    // canonical URL without child pages having to override this.
    canonical: "./",
  },
  openGraph: {
    type: "website",
    siteName: "StayNa",
    locale: "en_PH",
    title: "StayNa — Boarding-house management, finally calm",
    description:
      "Every room, bill, tenant, and peso in one calm app. Built for boarding houses in the Philippines.",
  },
  twitter: {
    card: "summary_large_image",
    title: "StayNa — Boarding-house management, finally calm",
    description:
      "Every room, bill, tenant, and peso in one calm app. Built for boarding houses in the Philippines.",
  },
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  themeColor: brand.sand,
};

// Brand CSS variables consumed by globals.css (focus ring, ::selection).
// Fed from lib/brand.ts so a rebrand is a one-file change.
const brandVars = {
  "--brand-accent": brand.accent,
  "--brand-tint": brand.tint,
  "--brand-ink": brand.ink,
} as React.CSSProperties;

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${bricolage.variable} ${dmSans.variable}`} style={brandVars}>
      <body className="font-sans antialiased">
        <a
          href="#main"
          className="sr-only focus:not-sr-only focus:fixed focus:left-4 focus:top-4 focus:z-[60] focus:rounded-xl focus:border focus:border-line focus:bg-surface focus:px-4 focus:py-3 focus:text-sm focus:font-medium focus:text-ink focus:shadow-lift"
        >
          Skip to content
        </a>
        <div
          aria-hidden
          className="paper-grain pointer-events-none fixed inset-0 -z-10 opacity-[0.05]"
        />
        <Nav />
        <main id="main">{children}</main>
        <Footer />
        {/* No-op until Web Analytics is enabled for the project in the Vercel dashboard. */}
        <Analytics />
      </body>
    </html>
  );
}
