import { Hero } from "@/components/sections/Hero";
import { TrustStrip } from "@/components/sections/TrustStrip";
import { Problem } from "@/components/sections/Problem";
import { Features } from "@/components/sections/Features";
import { HowItWorks } from "@/components/sections/HowItWorks";
import { OwnersTenants } from "@/components/sections/OwnersTenants";
import { Pricing, tiers } from "@/components/sections/Pricing";
import { Faq, faqs } from "@/components/sections/Faq";
import { WaitlistCta } from "@/components/sections/WaitlistCta";
import { SITE_URL } from "@/lib/brand";

// Structured data built from the same sources as the visible page
// (FAQ answers and ₱ pricing tiers), so it can never drift from the copy.
const structuredData = {
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "Organization",
      "@id": `${SITE_URL}/#organization`,
      name: "StayNa",
      url: `${SITE_URL}/`,
      // apple-icon.png is the full-resolution mark (532×512); icon.png is now a
      // 48×48 favicon — too small for a schema.org Organization logo.
      logo: `${SITE_URL}/apple-icon.png`,
      email: "hello@stayna.app",
      description:
        "Boarding-house management software built for the Philippines — rooms, rent, payments, and records in one calm app.",
    },
    {
      "@type": "SoftwareApplication",
      "@id": `${SITE_URL}/#app`,
      name: "StayNa",
      operatingSystem: "Android",
      applicationCategory: "BusinessApplication",
      url: `${SITE_URL}/`,
      description:
        "Invite-only boarding-house management: automated rent billing, proof-based payments, Statement-of-Account PDFs, maintenance tickets, catalog ordering, and arrears reporting.",
      author: { "@id": `${SITE_URL}/#organization` },
      offers: tiers.map((t) => ({
        "@type": "Offer",
        name: `${t.name} plan`,
        price: t.amount,
        priceCurrency: "PHP",
        description: t.tagline,
      })),
    },
    {
      "@type": "FAQPage",
      "@id": `${SITE_URL}/#faq`,
      mainEntity: faqs.map((f) => ({
        "@type": "Question",
        name: f.q,
        acceptedAnswer: { "@type": "Answer", text: f.a },
      })),
    },
  ],
};

export default function Home() {
  return (
    <>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(structuredData) }}
      />
      <Hero />
      <TrustStrip />
      <Problem />
      <Features />
      <HowItWorks />
      <OwnersTenants />
      <Pricing />
      <Faq />
      <WaitlistCta />
    </>
  );
}
