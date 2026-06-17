import * as React from "react";
import { cn } from "@/lib/utils";

type Tone = "paid" | "overdue" | "partial" | "accent" | "neutral";

const tones: Record<Tone, string> = {
  paid: "bg-sage/[0.14] text-sage",
  overdue: "bg-terracotta/[0.12] text-terracotta",
  partial: "bg-ochre/[0.16] text-ochre",
  accent: "bg-clay-tint text-clay-press",
  neutral: "bg-ink/[0.05] text-ink-soft",
};

interface BadgeProps extends React.HTMLAttributes<HTMLSpanElement> {
  tone?: Tone;
}

export function Badge({ tone = "neutral", className, children, ...props }: BadgeProps) {
  return (
    <span
      className={cn(
        "inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-xs font-medium",
        tones[tone],
        className
      )}
      {...props}
    >
      {children}
    </span>
  );
}
