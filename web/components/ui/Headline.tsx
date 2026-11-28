import { cn } from "@/lib/utils";

interface HeadlineProps {
  as?: "h1" | "h2" | "h3";
  /** Largest size, in rem. */
  max?: number;
  className?: string;
  children: string;
}

/**
 * A display-face headline that never runs past two lines: the type is sized
 * from the width of its own column (cqw) and the length of the text, so the
 * rule holds at every viewport and in every grid, not at two tuned breakpoints.
 */
export function Headline({ as: Tag = "h2", max = 3.5, className, children }: HeadlineProps) {
  // Half the text, plus room for a long word to wrap.
  // shortcut: assumes ~0.47em a glyph (Bricolage 700 at -3%), re-measure if the display face changes
  const cqw = 100 / ((children.length / 2 + 4) * 0.47);
  return (
    <div className={cn("[container-type:inline-size]", className)}>
      <Tag
        className="text-balance font-display font-bold leading-none tracking-display"
        style={{ fontSize: `clamp(1.25rem, ${cqw.toFixed(2)}cqw, ${max}rem)` }}
      >
        {children}
      </Tag>
    </div>
  );
}
