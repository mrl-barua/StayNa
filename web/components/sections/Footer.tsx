import Link from "next/link";
import { Logo } from "@/components/ui/Logo";
import { Section } from "@/components/ui/Section";

const cols = [
  {
    title: "Product",
    links: [
      { label: "Features", href: "/#features" },
      { label: "Pricing", href: "/#pricing" },
      { label: "FAQ", href: "/#faq" },
      { label: "Get the app", href: "/download" },
    ],
  },
  {
    title: "Get started",
    links: [
      { label: "Request access", href: "/#request" },
      { label: "Privacy", href: "/privacy" },
      { label: "Terms", href: "/terms" },
    ],
  },
];

export function Footer() {
  return (
    <footer className="border-t border-line bg-surface">
      <Section className="py-16">
        <div className="grid gap-10 md:grid-cols-[1.4fr_1fr_1fr] md:gap-8">
          <div className="max-w-xs">
            <Logo />
            <p className="mt-4 text-sm leading-relaxed text-ink-soft">
              Boarding-house management that stays calm — rooms, rent, and records in one place.{" "}
              <span className="text-ink">Stay na.</span>
            </p>
            <p className="mt-4 text-sm text-ink-soft">Made in the Philippines.</p>
          </div>

          {cols.map((c) => (
            <div key={c.title}>
              <p className="text-sm font-semibold text-ink">{c.title}</p>
              <ul className="mt-4 space-y-3">
                {c.links.map((l) => (
                  <li key={l.label}>
                    <Link
                      href={l.href}
                      className="text-sm text-ink-soft transition-colors hover:text-ink"
                    >
                      {l.label}
                    </Link>
                  </li>
                ))}
              </ul>
            </div>
          ))}
        </div>

        <div className="mt-12 flex flex-col items-start justify-between gap-4 border-t border-line pt-6 sm:flex-row sm:items-center">
          <p className="text-xs text-ink-soft">
            © {new Date().getFullYear()} StayNa. All rights reserved.
          </p>
          <a href="mailto:hello@stayna.app" className="text-xs text-ink-soft transition-colors hover:text-ink">
            hello@stayna.app
          </a>
        </div>
      </Section>
    </footer>
  );
}
