import { ArrowDown, ArrowRight, Check, FileDown } from "lucide-react";
import { Section } from "@/components/ui/Section";
import { Reveal } from "@/components/ui/Reveal";
import { ButtonLink } from "@/components/ui/Button";
import { PhoneFrame } from "@/components/ui/PhoneFrame";
import { BillsScreen } from "@/components/mockups/BillsScreen";

export function Hero() {
  return (
    <Section
      id="top"
      className="pt-28 sm:pt-32 lg:pt-36"
      containerClassName="grid items-center gap-14 lg:grid-cols-[1.05fr_0.95fr] lg:gap-10"
    >
      <div className="max-w-xl">
        <Reveal>
          <span className="inline-flex items-center gap-2 rounded-full border border-line bg-surface px-3 py-1 text-xs font-medium text-ink-soft">
            <span aria-hidden className="h-1.5 w-1.5 rounded-full bg-clay" />
            Boarding-house management · Philippines
          </span>
        </Reveal>

        <Reveal delay={0.05}>
          <h1 className="mt-5 text-balance font-serif text-display font-semibold text-ink">
            Bahay, organisado.
          </h1>
        </Reveal>

        <Reveal delay={0.1}>
          <p className="mt-5 text-pretty text-lg leading-relaxed text-ink-soft">
            StayNa keeps every room, bill, tenant, and peso in one calm place — so collecting rent
            feels less like chasing, and more like checking a list.
          </p>
        </Reveal>

        <Reveal delay={0.15}>
          <div className="mt-8 flex flex-col gap-3 sm:flex-row">
            <ButtonLink href="#request" size="lg" className="group">
              Request access
              <ArrowRight
                className="h-4 w-4 transition-transform group-hover:translate-x-0.5"
                aria-hidden
              />
            </ButtonLink>
            <ButtonLink href="#features" size="lg" variant="secondary">
              Take the tour
              <ArrowDown className="h-4 w-4" aria-hidden />
            </ButtonLink>
          </div>
        </Reveal>

        <Reveal delay={0.2}>
          <p className="mt-5 text-sm text-ink-faint">
            Invite-only while we onboard owners with care. No app store needed — we set you up.
          </p>
        </Reveal>
      </div>

      <Reveal delay={0.15}>
        <div className="relative mx-auto flex max-w-sm justify-center">
          <div
            aria-hidden
            className="absolute -inset-8 -z-10 rounded-[3rem] bg-clay-tint/50 blur-3xl"
          />
          <PhoneFrame className="md:animate-float">
            <BillsScreen />
          </PhoneFrame>

          {/* floating accents that hint at payments + SOA */}
          <div className="absolute -left-3 top-20 hidden rounded-2xl border border-line bg-paper/95 p-3 shadow-lift backdrop-blur sm:block">
            <div className="flex items-center gap-2.5">
              <span className="flex h-9 w-9 items-center justify-center rounded-full bg-sage/[0.16] text-sage">
                <Check className="h-[18px] w-[18px]" aria-hidden />
              </span>
              <div>
                <p className="text-xs font-semibold text-ink">Payment accepted</p>
                <p className="tnum text-[11px] text-ink-faint">₱4,500.00 · GCash</p>
              </div>
            </div>
          </div>

          <div className="absolute -right-3 bottom-16 hidden rounded-2xl border border-line bg-paper/95 p-3 shadow-lift backdrop-blur sm:block">
            <div className="flex items-center gap-2.5">
              <span className="flex h-9 w-9 items-center justify-center rounded-full bg-clay-tint text-clay">
                <FileDown className="h-[18px] w-[18px]" aria-hidden />
              </span>
              <div>
                <p className="text-xs font-semibold text-ink">SOA exported</p>
                <p className="text-[11px] text-ink-faint">June · PDF</p>
              </div>
            </div>
          </div>
        </div>
      </Reveal>
    </Section>
  );
}
