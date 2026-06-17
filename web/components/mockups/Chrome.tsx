import { Home, ReceiptText, Wrench, User } from "lucide-react";
import { cn } from "@/lib/utils";

/** Faux iOS status bar; pt-7 clears the PhoneFrame speaker pill. */
export function StatusBar({ className }: { className?: string }) {
  return (
    <div
      className={cn(
        "flex items-center justify-between px-5 pb-1 pt-7 text-[11px] font-semibold text-ink",
        className
      )}
    >
      <span className="tnum">9:41</span>
      <span aria-hidden className="flex items-center gap-1.5">
        <span className="inline-block h-2.5 w-2.5 rounded-[2px] bg-ink/70" />
        <span className="inline-block h-2.5 w-2.5 rounded-full border-2 border-ink/60" />
        <span className="inline-block h-2.5 w-4 rounded-[2px] border border-ink/50" />
      </span>
    </div>
  );
}

const tabs = [
  { icon: Home, label: "Home" },
  { icon: ReceiptText, label: "Bills" },
  { icon: Wrench, label: "Tickets" },
  { icon: User, label: "Profile" },
];

/** Nods to the app's real floating pill bottom nav — active tab expands into a tinted pill. */
export function PillNav({ active = "Bills" }: { active?: string }) {
  return (
    <div className="px-4 pb-4 pt-2">
      <div className="mx-auto flex items-center justify-between rounded-full border border-line bg-surface/95 px-2.5 py-2">
        {tabs.map(({ icon: Icon, label }) => {
          const isActive = label === active;
          return (
            <div
              key={label}
              className={cn(
                "flex items-center gap-1.5 rounded-full px-3 py-1.5 text-xs font-medium transition-colors",
                isActive ? "bg-clay-tint text-clay-press" : "text-ink-faint"
              )}
            >
              <Icon
                className="h-[18px] w-[18px]"
                strokeWidth={isActive ? 2.2 : 1.8}
                aria-hidden
              />
              {isActive && <span>{label}</span>}
            </div>
          );
        })}
      </div>
    </div>
  );
}
