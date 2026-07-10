import { ImageResponse } from "next/og";
import { brand } from "@/lib/brand";

export const runtime = "edge";
export const alt = "StayNa — Boarding-house management, finally calm";
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

export default async function OpengraphImage() {
  /* Satori (ImageResponse) cannot use the site's next/font woff2 output, so the
     brand fonts are vendored as static latin TTFs in assets/fonts/ and loaded
     via the documented fetch(new URL(...), import.meta.url) pattern. Fetched
     inside the handler (not module scope) so the build-time module evaluation
     in Node — where the bundled asset URL is relative — never runs it. */
  const [fraunces, inter] = await Promise.all([
    fetch(new URL("../assets/fonts/fraunces-latin-700.ttf", import.meta.url)).then((res) =>
      res.arrayBuffer()
    ),
    fetch(new URL("../assets/fonts/inter-latin-400.ttf", import.meta.url)).then((res) =>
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
          background: brand.sand,
          padding: "80px",
          fontFamily: "Inter",
        }}
      >
        <div
          style={{
            display: "flex",
            alignItems: "center",
            fontFamily: "Fraunces",
            fontSize: 40,
            fontWeight: 700,
            color: brand.ink,
          }}
        >
          <span>Stay</span>
          <span style={{ color: brand.accent }}>Na.</span>
        </div>

        <div style={{ display: "flex", flexDirection: "column" }}>
          <div
            style={{
              fontFamily: "Fraunces",
              fontSize: 88,
              fontWeight: 700,
              color: brand.ink,
              lineHeight: 1.04,
            }}
          >
            Bahay, organisado.
          </div>
          <div style={{ fontSize: 33, color: brand.inkSoft, marginTop: 26, maxWidth: 900, lineHeight: 1.4 }}>
            Every room, bill, tenant, and peso — in one calm app. For boarding houses in the
            Philippines.
          </div>
        </div>

        <div style={{ display: "flex", alignItems: "center", fontSize: 25, color: brand.inkSoft }}>
          <div
            style={{ width: 12, height: 12, borderRadius: 99, background: brand.accent, marginRight: 16 }}
          />
          <span>Automated rent · Proof-based payments · Statement of Account</span>
        </div>
      </div>
    ),
    {
      ...size,
      fonts: [
        { name: "Fraunces", data: fraunces, style: "normal", weight: 700 },
        { name: "Inter", data: inter, style: "normal", weight: 400 },
      ],
    }
  );
}
