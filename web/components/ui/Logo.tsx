import { cn } from "@/lib/utils";

export function Logo({ className }: { className?: string }) {
  return (
    <span
      className={cn(
        "font-serif text-xl font-semibold tracking-tight text-ink",
        className
      )}
    >
      Stay<span className="text-clay">Na</span>
      <span aria-hidden className="text-clay">
        .
      </span>
    </span>
  );
}
