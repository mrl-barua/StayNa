import { ImageResponse } from "next/og";

export const runtime = "edge";
export const alt = "StayNa — Boarding-house management, finally calm";
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

export default function OpengraphImage() {
  return new ImageResponse(
    (
      <div
        style={{
          height: "100%",
          width: "100%",
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          background: "#F7F3EC",
          padding: "80px",
          fontFamily: "Georgia, serif",
        }}
      >
        <div style={{ display: "flex", alignItems: "center", fontSize: 40, fontWeight: 700, color: "#1C1A17" }}>
          <span>Stay</span>
          <span style={{ color: "#B25C3B" }}>Na.</span>
        </div>

        <div style={{ display: "flex", flexDirection: "column" }}>
          <div style={{ fontSize: 88, fontWeight: 700, color: "#1C1A17", lineHeight: 1.04 }}>
            Bahay, organisado.
          </div>
          <div style={{ fontSize: 33, color: "#6B6357", marginTop: 26, maxWidth: 900, lineHeight: 1.4 }}>
            Every room, bill, tenant, and peso — in one calm app. For boarding houses in the
            Philippines.
          </div>
        </div>

        <div style={{ display: "flex", alignItems: "center", fontSize: 25, color: "#6B6357" }}>
          <div
            style={{ width: 12, height: 12, borderRadius: 99, background: "#B25C3B", marginRight: 16 }}
          />
          <span>Automated rent · Proof-based payments · Statement of Account</span>
        </div>
      </div>
    ),
    { ...size }
  );
}
