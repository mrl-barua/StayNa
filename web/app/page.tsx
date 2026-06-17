import { Hero } from "@/components/sections/Hero";
import { TrustStrip } from "@/components/sections/TrustStrip";
import { Problem } from "@/components/sections/Problem";
import { Features } from "@/components/sections/Features";
import { HowItWorks } from "@/components/sections/HowItWorks";
import { OwnersTenants } from "@/components/sections/OwnersTenants";
import { Pricing } from "@/components/sections/Pricing";
import { Faq } from "@/components/sections/Faq";
import { WaitlistCta } from "@/components/sections/WaitlistCta";

export default function Home() {
  return (
    <>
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
