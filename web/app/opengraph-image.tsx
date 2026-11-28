import { ImageResponse } from "next/og";
import { brand } from "@/lib/brand";

export const runtime = "edge";
export const alt = "StayNa — Boarding-house management, finally calm";
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

export default async function OpengraphImage() {
  /* Satori (ImageResponse) cannot use the site's next/font woff2 output, so the
     brand fonts are vendored as static TTFs in assets/fonts/ and loaded
     via the documented fetch(new URL(...), import.meta.url) pattern. Fetched
     inside the handler (not module scope) so the build-time module evaluation
     in Node — where the bundled asset URL is relative — never runs it. */
  const [bricolage, dmSans] = await Promise.all([
    fetch(new URL("../assets/fonts/BricolageGrotesque-Bold.ttf", import.meta.url)).then((res) =>
      res.arrayBuffer()
    ),
    fetch(new URL("../assets/fonts/DMSans-400.ttf", import.meta.url)).then((res) =>
      res.arrayBuffer()
    ),
  ]);

  return new ImageResponse(
    (
      <div
        style={{
          height: "100%",
          width: "100%",
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          background: brand.ground,
          color: brand.ink,
          padding: "72px 80px",
          fontFamily: "DM Sans",
        }}
      >
        <div
          style={{
            display: "flex",
            alignItems: "center",
            fontFamily: "Bricolage Grotesque",
            fontSize: 48,
            fontWeight: 700,
            letterSpacing: "-0.04em",
          }}
        >
          <svg width="72" height="72" viewBox="0 0 120 120" style={{ marginRight: 20 }}>
            <rect width="120" height="120" rx="34" fill={brand.ink} />
            <path d="M37 98V58a23 23 0 0 1 46 0v40z" fill={brand.butter} />
            <circle cx="71" cy="74" r="5.5" fill={brand.ink} />
          </svg>
          <span>StayNa</span>
        </div>

        <div style={{ display: "flex", flexDirection: "column" }}>
          <div
            style={{
              fontFamily: "Bricolage Grotesque",
              fontSize: 112,
              fontWeight: 700,
              lineHeight: 0.95,
              letterSpacing: "-0.03em",
            }}
          >
            Bahay, organisado.
          </div>
          <div style={{ fontSize: 30, marginTop: 28, maxWidth: 860, lineHeight: 1.4 }}>
            Every room, bill, tenant, and peso — in one calm app. For boarding houses in the
            Philippines.
          </div>
        </div>

        <div style={{ display: "flex", fontSize: 25 }}>
          Automated rent · Proof-based payments · Statement of Account
        </div>
      </div>
    ),
    {
      ...size,
      fonts: [
        { name: "Bricolage Grotesque", data: bricolage, style: "normal", weight: 700 },
        { name: "DM Sans", data: dmSans, style: "normal", weight: 400 },
      ],
    }
  );
}
