import { cn } from "@/lib/utils";

/** The mark (a door in a room). Its three fills are the brand's ink and butter. */
export function LogoMark({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 120 120" aria-hidden className={className}>
      <rect width="120" height="120" rx="34" fill="#111114" />
      <path d="M37 98V58a23 23 0 0 1 46 0v40z" fill="#FFD84D" />
      <circle cx="71" cy="74" r="5.5" fill="#111114" />
    </svg>
  );
}

export function Logo({ className }: { className?: string }) {
  return (
    <span
      className={cn(
        "inline-flex items-center gap-2.5 font-display text-2xl font-bold tracking-hero text-ink",
        className
      )}
    >
      <LogoMark className="h-9 w-9" />
      StayNa
    </span>
  );
}
