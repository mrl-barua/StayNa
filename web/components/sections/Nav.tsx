import Link from "next/link";
import { Logo } from "@/components/ui/Logo";
import { ButtonLink } from "@/components/ui/Button";

const links = [
  { href: "/#features", label: "Features" },
  { href: "/#pricing", label: "Pricing" },
  { href: "/#faq", label: "FAQ" },
];

export function Nav() {
  return (
    <header className="bg-ground px-5 sm:px-8">
      <nav
        aria-label="Primary"
        className="mx-auto flex max-w-6xl flex-wrap items-center justify-between gap-x-7 py-3 md:py-5"
      >
        <Link
          href="/#top"
          aria-label="StayNa — home"
          className="inline-flex min-h-11 items-center rounded-full md:mr-auto"
        >
          <Logo />
        </Link>

        {/* Below md the three links wrap onto their own row, under the logo and the button. */}
        <div className="order-last flex w-full gap-7 md:order-none md:w-auto">
          {links.map((l) => (
            <Link
              key={l.href}
              href={l.href}
              className="inline-flex min-h-11 items-center font-medium text-ink underline-offset-4 hover:underline"
            >
              {l.label}
            </Link>
          ))}
        </div>

        <ButtonLink href="/#request" size="md">
          Request access
        </ButtonLink>
      </nav>
    </header>
  );
}
