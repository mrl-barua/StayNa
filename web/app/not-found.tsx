import { ArrowLeft } from "lucide-react";
import { Section } from "@/components/ui/Section";
import { ButtonLink } from "@/components/ui/Button";
import { Eyebrow } from "@/components/ui/Eyebrow";
import { Headline } from "@/components/ui/Headline";

export default function NotFound() {
  return (
    <Section className="pt-8 sm:pt-14" containerClassName="max-w-2xl">
      <Eyebrow>404</Eyebrow>
      <Headline as="h1" max={4.5} className="mt-4">
        Walang ganyang kwarto dito.
      </Headline>
      <p className="mt-6 text-pretty text-lg">
        This page doesn’t exist — maybe it moved, or the link had a typo. Let’s head back to the
        front desk.
      </p>
      <ButtonLink href="/" variant="accent" className="mt-8">
        <ArrowLeft className="h-4 w-4" aria-hidden />
        Back to home
      </ButtonLink>
    </Section>
  );
}
