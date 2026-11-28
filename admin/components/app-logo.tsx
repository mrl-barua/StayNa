/** The StayNa mark: a door in a room. Brand colours are fixed in both themes. */
export function AppLogo({ size = 32 }: { size?: number }) {
  return (
    <svg
      viewBox="0 0 120 120"
      width={size}
      height={size}
      role="img"
      aria-label="StayNa"
      className="shrink-0"
    >
      <rect width="120" height="120" rx="34" fill="#111114" />
      <path d="M37 98V58a23 23 0 0 1 46 0v40z" fill="#FFD84D" />
      <circle cx="71" cy="74" r="5.5" fill="#111114" />
    </svg>
  );
}
