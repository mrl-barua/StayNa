import * as React from "react";
import { Badge } from "@/components/ui/Badge";

type Row = {
  title: string;
  note: string;
  status: string;
  tone: React.ComponentProps<typeof Badge>["tone"];
};

/** The app's list card: rows separated by space, a status chip trailing. */
function ListCard({ label, rows }: { label: string; rows: Row[] }) {
  return (
    <div
      role="img"
      aria-label={label}
      className="mx-auto w-full max-w-md space-y-5 rounded-3xl bg-surface p-5"
    >
      {rows.map((r) => (
        <div key={r.title} className="flex items-center justify-between gap-4">
          <div>
            <p className="font-semibold">{r.title}</p>
            <p className="text-small text-muted">{r.note}</p>
          </div>
          <Badge tone={r.tone}>{r.status}</Badge>
        </div>
      ))}
    </div>
  );
}

export function RoomsCard() {
  return (
    <ListCard
      label="Rooms in the StayNa app: Room 1 has one bed free, Room 2 is full, Room 3 has one bed free."
      rows={[
        { title: "Room 1", note: "₱3,000 monthly · 1 of 2 beds", status: "1 bed free", tone: "paid" },
        { title: "Room 2", note: "₱4,500 monthly · 1 of 1 bed", status: "Full", tone: "neutral" },
        { title: "Room 3", note: "₱3,500 monthly · 1 of 2 beds", status: "1 bed free", tone: "paid" },
      ]}
    />
  );
}

export function BillsCard() {
  return (
    <ListCard
      label="Bills in the StayNa app: electricity overdue, November rent partially paid, water unpaid."
      rows={[
        { title: "Electricity (Oct)", note: "Was due Nov 19", status: "Overdue", tone: "overdue" },
        { title: "November rent", note: "₱1,500 left of ₱3,000", status: "Partial", tone: "partial" },
        { title: "Water", note: "Due Dec 5", status: "Unpaid", tone: "neutral" },
      ]}
    />
  );
}
