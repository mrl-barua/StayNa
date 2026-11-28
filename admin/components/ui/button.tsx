import * as React from "react";
import { Slot } from "@radix-ui/react-slot";
import { cva, type VariantProps } from "class-variance-authority";
import { cn } from "@/lib/utils";

/* Filled pills. `default` (accent) is the one primary action on a page, `ink`
   the second, `secondary`/`outline` the rest. `destructive` is the overdue
   tint that opens a destructive flow; `destructiveSolid` is its final confirm. */
const buttonVariants = cva(
  "inline-flex items-center justify-center gap-2 whitespace-nowrap rounded-full text-sm font-semibold transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 focus-visible:ring-offset-background disabled:pointer-events-none disabled:opacity-50 [&_svg]:size-4 [&_svg]:shrink-0",
  {
    variants: {
      variant: {
        default: "bg-primary text-primary-foreground hover:bg-primary/90",
        // Inverts in dark theme, where ink on the dark surface has no contrast.
        ink: "bg-foreground text-background hover:bg-foreground/85",
        destructive: "bg-overdue-bg text-overdue hover:bg-overdue-bg/80",
        destructiveSolid:
          "bg-destructive text-destructive-foreground hover:bg-destructive/90",
        // Surface on the ground; one tone down (sunk) when it sits on a card or dialog.
        outline:
          "bg-card text-card-foreground hover:bg-sunk [.bg-card_&]:bg-sunk [.bg-card_&]:hover:bg-sunk/70",
        secondary: "bg-sunk text-foreground hover:bg-sunk/80",
        ghost: "hover:bg-sunk",
        link: "text-foreground underline underline-offset-4",
      },
      size: {
        // 44px is the tap-target floor; `sm` drops to 36 only for a fine pointer.
        default: "h-11 px-5",
        sm: "h-11 px-4 [@media(pointer:fine)]:h-9",
        lg: "h-14 px-8 text-base",
        icon: "h-11 w-11",
      },
    },
    defaultVariants: { variant: "default", size: "default" },
  },
);

export interface ButtonProps
  extends React.ButtonHTMLAttributes<HTMLButtonElement>,
    VariantProps<typeof buttonVariants> {
  asChild?: boolean;
}

const Button = React.forwardRef<HTMLButtonElement, ButtonProps>(
  ({ className, variant, size, asChild = false, ...props }, ref) => {
    const Comp = asChild ? Slot : "button";
    return (
      <Comp
        className={cn(buttonVariants({ variant, size, className }))}
        ref={ref}
        {...props}
      />
    );
  },
);
Button.displayName = "Button";

export { Button, buttonVariants };
