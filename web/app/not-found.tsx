import { ArrowLeft } from "lucide-react";
import { Section } from "@/components/ui/Section";
import { ButtonLink } from "@/components/ui/Button";
import { Eyebrow } from "@/components/ui/Eyebrow";

export default function NotFound() {
  return (
    <Section className="pb-24 pt-40 sm:pt-48" containerClassName="max-w-xl text-center">
      <Eyebrow>404</Eyebrow>
      <h1 className="mt-4 text-balance font-serif text-display-sm font-semibold text-ink">
        Walang ganyang kwarto dito.
      </h1>
      <p className="mt-4 text-pretty text-lg text-ink-soft">
        This page doesn’t exist — maybe it moved, or the link had a typo. Let’s head back to the
        front desk.
      </p>
      <div className="mt-8 flex justify-center">
        <ButtonLink href="/" size="lg">
          <ArrowLeft className="h-4 w-4" aria-hidden />
          Back to home
        </ButtonLink>
      </div>
    </Section>
  );
}
