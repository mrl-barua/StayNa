/** The owner's payment review: an ink hero card, then the two decisions. */
export function PaymentReview() {
  return (
    <div
      role="img"
      aria-label="Payment review in the StayNa app: Mark Bautista paid ₱500 toward November rent of ₱2,500, with Reject and Accept actions."
      className="mx-auto w-full max-w-md"
    >
      <div className="rounded-3xl bg-ink p-5 text-surface">
        <p>Mark Bautista paid</p>
        <p className="mt-3 font-display text-7xl font-bold leading-[0.85] tracking-hero tabular-nums">
          ₱500
        </p>
        <p className="mt-4 text-small">toward November rent of ₱2,500</p>
      </div>
      <div className="mt-3 grid grid-cols-2 gap-3 font-semibold">
        <span className="flex h-14 items-center justify-center rounded-full bg-overdue-bg text-overdue">
          Reject
        </span>
        <span className="flex h-14 items-center justify-center rounded-full bg-accent text-surface">
          Accept
        </span>
      </div>
    </div>
  );
}
