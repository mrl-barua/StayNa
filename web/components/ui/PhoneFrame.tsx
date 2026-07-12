import * as React from "react";
import { cn } from "@/lib/utils";

interface PhoneFrameProps {
  children: React.ReactNode;
  className?: string;
}

/** A warm-bezel phone frame. Screens render a faux status bar with pt-8 to clear the speaker. */
export function PhoneFrame({ children, className }: PhoneFrameProps) {
  return (
    <div className={cn("relative w-full max-w-[300px]", className)}>
      <div className="rounded-[2.6rem] border border-ink/10 bg-ink p-2.5 shadow-frame">
        {/* font-sans: the real app never shows a serif — pin the mockup screens to the
            sans stack here so no descendant can leak Fraunces via an inherited default. */}
        <div className="relative overflow-hidden rounded-[2.05rem] bg-paper font-sans">
          <div
            aria-hidden
            className="absolute left-1/2 top-2.5 z-20 h-1.5 w-16 -translate-x-1/2 rounded-full bg-white/25"
          />
          {children}
        </div>
      </div>
    </div>
  );
}
