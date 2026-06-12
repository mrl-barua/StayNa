// PHT is fixed UTC+8 with no DST, so a constant offset is exact.
const MANILA_UTC_OFFSET_MS = 8 * 60 * 60 * 1000;

/** Today's date in Asia/Manila as a UTC-midnight Date (matches @db.Date storage). */
export function manilaToday(): Date {
  const shifted = new Date(Date.now() + MANILA_UTC_OFFSET_MS);
  return new Date(
    Date.UTC(
      shifted.getUTCFullYear(),
      shifted.getUTCMonth(),
      shifted.getUTCDate(),
    ),
  );
}
