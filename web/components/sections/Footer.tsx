import Link from "next/link";
import { Section } from "@/components/ui/Section";

const links = [
  { label: "Features", href: "/#features" },
  { label: "Pricing", href: "/#pricing" },
  { label: "FAQ", href: "/#faq" },
  { label: "Get the app", href: "/download" },
  { label: "Request access", href: "/#request" },
  { label: "Privacy", href: "/privacy" },
  { label: "Terms", href: "/terms" },
  { label: "hello@stayna.app", href: "mailto:hello@stayna.app" },
];

export function Footer() {
  return (
    <footer className="bg-butter">
      <Section className="pb-10 sm:pb-12 sm:pt-16">
        <div className="grid gap-6 lg:grid-cols-[1fr_2fr] lg:gap-12">
          <p className="max-w-sm text-sm leading-relaxed">
            Boarding-house management that stays calm — rooms, rent, and records in one place. Stay
            na. Made in the Philippines.
          </p>

          <ul className="flex flex-wrap gap-x-6 lg:justify-end">
            {links.map((l) => (
              <li key={l.label}>
                <Link
                  href={l.href}
                  className="inline-flex min-h-11 items-center text-sm font-semibold underline underline-offset-4"
                >
                  {l.label}
                </Link>
              </li>
            ))}
          </ul>
        </div>

        {/* The wordmark, sized from the column so it fills the width without overflowing. */}
        <div className="mt-8 [container-type:inline-size]">
          <p className="font-display text-[29cqw] font-bold leading-[0.9] tracking-hero">StayNa</p>
        </div>

        <p className="mt-6 text-small">© {new Date().getFullYear()} StayNa. All rights reserved.</p>
      </Section>
    </footer>
  );
}
