import * as React from "react";
import { cn } from "@/lib/utils";

/* Filled pills. Accent is opt-in: one per section at most. */
type Variant = "ink" | "accent" | "surface";
type Size = "md" | "lg";

const base =
  "inline-flex items-center justify-center gap-2 rounded-full font-semibold transition-colors duration-200 disabled:pointer-events-none disabled:opacity-60";

const variants: Record<Variant, string> = {
  ink: "bg-ink text-surface hover:bg-ink-raised",
  accent: "bg-accent text-surface hover:bg-accent-deep",
  surface: "bg-surface text-ink hover:bg-sunk",
};

const sizes: Record<Size, string> = {
  md: "h-11 px-5 text-sm", // 44: the tap floor
  lg: "h-14 px-7 text-base", // 56: main actions
};

export interface ButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: Variant;
  size?: Size;
}

export function Button({ className, variant = "ink", size = "lg", ...props }: ButtonProps) {
  return <button className={cn(base, variants[variant], sizes[size], className)} {...props} />;
}

export interface ButtonLinkProps extends React.AnchorHTMLAttributes<HTMLAnchorElement> {
  variant?: Variant;
  size?: Size;
}

export function ButtonLink({ className, variant = "ink", size = "lg", ...props }: ButtonLinkProps) {
  return <a className={cn(base, variants[variant], sizes[size], className)} {...props} />;
}
