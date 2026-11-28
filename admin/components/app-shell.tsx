"use client";

import * as React from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { AppLogo } from "@/components/app-logo";
import { ChangePasswordDialog } from "@/components/change-password-dialog";
import { useTheme } from "next-themes";
import { cn } from "@/lib/utils";

const NAV_ITEMS = [
  { href: "/owners", label: "Owners" },
  { href: "/waitlist", label: "Access requests" },
  { href: "/invites", label: "Invite codes" },
  { href: "/audit-logs", label: "Audit log" },
  { href: "/admins", label: "Admins" },
];

/* Sidebar items are pills: ink for the active page, plain text otherwise. */
const ITEM =
  "flex min-h-11 shrink-0 items-center rounded-full px-4 text-[15px] font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring";
const ITEM_IDLE = "text-foreground hover:bg-sunk";

function ThemeItem() {
  const { resolvedTheme, setTheme } = useTheme();
  // next-themes resolves the theme on the client only; keep the first render
  // stable to avoid a hydration mismatch.
  const [mounted, setMounted] = React.useState(false);
  React.useEffect(() => setMounted(true), []);
  const isDark = mounted && resolvedTheme === "dark";
  return (
    <button
      type="button"
      className={cn(ITEM, ITEM_IDLE)}
      onClick={() => setTheme(isDark ? "light" : "dark")}
    >
      {isDark ? "Light theme" : "Dark theme"}
    </button>
  );
}

export function AppShell({ children }: { children: React.ReactNode }) {
  const router = useRouter();
  const pathname = usePathname();
  const [changePasswordOpen, setChangePasswordOpen] = React.useState(false);

  const logout = React.useCallback(async () => {
    await fetch("/api/auth/logout", { method: "POST" });
    router.replace("/login");
    router.refresh();
  }, [router]);

  return (
    <div className="min-h-dvh lg:flex">
      {/* White sidebar. Below `lg` it stacks above the content: the logo,
          then the nav and account items as one row of pills that scrolls
          sideways. */}
      <aside className="flex shrink-0 flex-col gap-2 bg-card p-4 lg:sticky lg:top-0 lg:h-dvh lg:w-60 lg:gap-6">
        <div className="flex items-center gap-2.5 px-2 py-1">
          <AppLogo size={36} />
          <span className="font-display text-xl font-bold tracking-[-0.04em]">
            StayNa admin
          </span>
        </div>
        <div className="flex gap-1 overflow-x-auto lg:flex-1 lg:flex-col lg:overflow-visible">
          <nav
            className="flex gap-1 lg:flex-col"
            aria-label="Primary"
          >
            {NAV_ITEMS.map(({ href, label }) => {
              // Owners is active for the dashboard and any owner drill-down.
              const isActive =
                pathname === href || pathname.startsWith(`${href}/`);
              return (
                <Link
                  key={href}
                  href={href}
                  aria-current={isActive ? "page" : undefined}
                  className={cn(
                    ITEM,
                    // Inverts in dark theme (light pill, dark text) so it stays visible.
                    isActive ? "bg-foreground text-background" : ITEM_IDLE,
                  )}
                >
                  {label}
                </Link>
              );
            })}
          </nav>
          <div className="flex gap-1 lg:mt-auto lg:flex-col">
            <ThemeItem />
            <button
              type="button"
              className={cn(ITEM, ITEM_IDLE)}
              onClick={() => setChangePasswordOpen(true)}
            >
              Change password
            </button>
            <button
              type="button"
              className={cn(ITEM, ITEM_IDLE)}
              onClick={() => void logout()}
            >
              Log out
            </button>
          </div>
        </div>
      </aside>

      <ChangePasswordDialog
        open={changePasswordOpen}
        onOpenChange={setChangePasswordOpen}
      />

      <main className="min-w-0 flex-1 px-4 py-6 sm:px-8 lg:px-10 lg:py-8">
        <div className="mx-auto max-w-6xl">{children}</div>
      </main>
    </div>
  );
}
