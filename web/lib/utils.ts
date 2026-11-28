import { clsx, type ClassValue } from "clsx";
import { extendTailwindMerge } from "tailwind-merge";

// The theme's own font sizes: without this, tailwind-merge reads "text-small"
// as a colour and drops it next to "text-ink".
const twMerge = extendTailwindMerge({
  extend: { classGroups: { "font-size": [{ text: ["small", "title", "display-sm"] }] } },
});

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}
