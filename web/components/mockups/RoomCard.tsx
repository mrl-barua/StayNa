import { BedDouble, Users } from "lucide-react";
import { Badge } from "@/components/ui/Badge";

export function RoomCard() {
  return (
    <div className="w-full rounded-2xl border border-line bg-paper p-4 shadow-soft">
      <div className="flex items-start justify-between gap-3">
        <div>
          <p className="font-medium text-ink">Room 2</p>
          <p className="mt-0.5 text-xs text-ink-faint">Sunrise Boarding House</p>
        </div>
        <Badge tone="partial">2 / 3 beds</Badge>
      </div>
      <div className="mt-4 flex items-center gap-4 text-xs text-ink-soft">
        <span className="inline-flex items-center gap-1.5">
          <Users className="h-4 w-4" aria-hidden /> 2 tenants
        </span>
        <span className="inline-flex items-center gap-1.5">
          <BedDouble className="h-4 w-4" aria-hidden /> 1 open bed
        </span>
      </div>
      <div className="mt-4 flex items-center justify-between border-t border-line pt-3">
        <span className="text-xs text-ink-faint">Monthly rate</span>
        <span className="tnum text-sm font-semibold text-ink">₱4,500.00</span>
      </div>
    </div>
  );
}
