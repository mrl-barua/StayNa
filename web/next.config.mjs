/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  // Marketing site: keep production builds green even if a lint rule trips.
  // Run `npm run lint` separately for the full report.
  eslint: { ignoreDuringBuilds: true },
};

export default nextConfig;
