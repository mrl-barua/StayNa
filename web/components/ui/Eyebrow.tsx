import * as React from "react";
import { cn } from "@/lib/utils";

/** A plain sentence-case label above a headline. */
export function Eyebrow({
  children,
  className,
}: {
  children: React.ReactNode;
  className?: string;
}) {
  return <p className={cn("text-sm font-semibold text-ink", className)}>{children}</p>;
}
