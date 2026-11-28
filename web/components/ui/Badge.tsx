import * as React from "react";
import { cn } from "@/lib/utils";

type Tone = "paid" | "overdue" | "partial" | "info" | "neutral";

const tones: Record<Tone, string> = {
  paid: "bg-paid-bg text-paid",
  overdue: "bg-overdue-bg text-overdue",
  partial: "bg-partial-bg text-partial",
  info: "bg-info-bg text-info",
  neutral: "bg-neutral-bg text-neutral",
};

interface BadgeProps extends React.HTMLAttributes<HTMLSpanElement> {
  tone?: Tone;
}

/** Status chip: a pill at 13/600. The word carries the status. */
export function Badge({ tone = "neutral", className, children, ...props }: BadgeProps) {
  return (
    <span
      className={cn(
        "inline-flex h-8 shrink-0 items-center whitespace-nowrap rounded-full px-3 text-small font-semibold",
        tones[tone],
        className
      )}
      {...props}
    >
      {children}
    </span>
  );
}
