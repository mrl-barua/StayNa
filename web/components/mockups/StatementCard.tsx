const rows = [
  { title: "November rent", note: "Nov 1 · charge", amount: "₱2,500.00" },
  { title: "GCash payment", note: "Nov 6 · paid", amount: "−₱500.00" },
  { title: "Electricity", note: "Nov 10 · charge", amount: "₱612.50" },
];

/** A statement of account: dated entries, then the closing balance. */
export function StatementCard() {
  return (
    <div
      role="img"
      aria-label="A statement of account in the StayNa app for Mark Bautista, Nov 1 to Nov 28, 2026, closing at ₱2,612.50."
      className="mx-auto w-full max-w-md rounded-3xl bg-surface p-5"
    >
      <p className="font-display text-title font-bold">Statement of account</p>
      <p className="mt-1 text-small text-muted">Mark Bautista · Nov 1 – Nov 28, 2026</p>
      <div className="mt-5 space-y-5">
        {rows.map((r) => (
          <div key={r.title} className="flex items-center justify-between gap-4">
            <div>
              <p className="font-semibold">{r.title}</p>
              <p className="text-small text-muted">{r.note}</p>
            </div>
            <span className="font-display font-bold tabular-nums">{r.amount}</span>
          </div>
        ))}
      </div>
      <div className="mt-5 flex items-center justify-between gap-4 rounded-2xl bg-sunk p-4">
        <span>Closing balance</span>
        <span className="font-display text-title font-bold tabular-nums">₱2,612.50</span>
      </div>
    </div>
  );
}
