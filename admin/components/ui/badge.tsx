import * as React from "react";
import { cva, type VariantProps } from "class-variance-authority";
import { cn } from "@/lib/utils";

/* Status chip: a pill at 13/600. The word carries the meaning; the colour pair
   only backs it up. */
const badgeVariants = cva(
  "inline-flex items-center gap-1 whitespace-nowrap rounded-full px-3 py-1 text-[13px] font-semibold leading-tight",
  {
    variants: {
      variant: {
        default: "bg-info-bg text-info",
        success: "bg-paid-bg text-paid",
        warning: "bg-partial-bg text-partial",
        destructive: "bg-overdue-bg text-overdue",
        outline: "bg-neutral-bg text-neutral",
      },
    },
    defaultVariants: { variant: "default" },
  },
);

export interface BadgeProps
  extends React.HTMLAttributes<HTMLDivElement>,
    VariantProps<typeof badgeVariants> {}

function Badge({ className, variant, ...props }: BadgeProps) {
  return <div className={cn(badgeVariants({ variant }), className)} {...props} />;
}

export { Badge, badgeVariants };
