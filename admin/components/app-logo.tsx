import Image from "next/image";

export function AppLogo({ size = 32 }: { size?: number }) {
  return (
    <Image
      src="/stayna-logo.png"
      alt="StayNa"
      width={size}
      height={size}
      priority
    />
  );
}
