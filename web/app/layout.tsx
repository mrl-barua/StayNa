import type { Metadata } from "next";
import { Fraunces, Inter } from "next/font/google";
import "./globals.css";
import { Nav } from "@/components/sections/Nav";
import { Footer } from "@/components/sections/Footer";

const fraunces = Fraunces({
  subsets: ["latin"],
  variable: "--font-fraunces",
  display: "swap",
});

const inter = Inter({
  subsets: ["latin"],
  variable: "--font-inter",
  display: "swap",
});

const description =
  "StayNa keeps every room, bill, tenant, and peso in one calm app. Automated rent, proof-based payments, and formal Statement-of-Account exports — built for boarding houses in the Philippines.";

export const metadata: Metadata = {
  metadataBase: new URL("https://stayna.app"),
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

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${fraunces.variable} ${inter.variable}`}>
      <body className="font-sans antialiased">
        <div
          aria-hidden
          className="paper-grain pointer-events-none fixed inset-0 -z-10 opacity-[0.05]"
        />
        <Nav />
        <main>{children}</main>
        <Footer />
      </body>
    </html>
  );
}
