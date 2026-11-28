import { ArrowDown, ArrowRight } from "lucide-react";
import { Section } from "@/components/ui/Section";
import { Reveal } from "@/components/ui/Reveal";
import { ButtonLink } from "@/components/ui/Button";
import { Eyebrow } from "@/components/ui/Eyebrow";
import { Headline } from "@/components/ui/Headline";
import { BillTicket } from "@/components/mockups/BillTicket";

export function Hero() {
  return (
    <Section
      id="top"
      className="pt-8 sm:pt-14"
      containerClassName="grid items-center gap-12 lg:grid-cols-[1.25fr_0.75fr] lg:gap-20"
    >
      <div>
        <Eyebrow>Boarding-house management · Philippines</Eyebrow>
        <Headline as="h1" max={6} className="mt-4">
          Bahay, organisado.
        </Headline>

        <p className="mt-6 max-w-xl text-pretty text-lg leading-relaxed sm:text-xl">
          StayNa keeps every room, bill, tenant, and peso in one calm place — so collecting rent
          feels less like chasing, and more like checking a list.
        </p>

        <div className="mt-8 flex flex-col gap-3 sm:flex-row">
          <ButtonLink href="#request" variant="accent" className="group">
            Request access
            <ArrowRight
              className="h-4 w-4 transition-transform group-hover:translate-x-0.5"
              aria-hidden
            />
          </ButtonLink>
          <ButtonLink href="#features" variant="surface">
            Take the tour
            <ArrowDown className="h-4 w-4" aria-hidden />
          </ButtonLink>
        </div>

        <p className="mt-6 max-w-md text-sm text-muted">
          Invite-only while we onboard owners with care. No app store needed — we set you up.
        </p>
      </div>

      <Reveal delay={0.1}>
        <BillTicket />
      </Reveal>
    </Section>
  );
}
