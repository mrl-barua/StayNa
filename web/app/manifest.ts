import type { MetadataRoute } from "next";
import { brand } from "@/lib/brand";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "StayNa — Boarding-house management, finally calm",
    short_name: "StayNa",
    description:
      "Every room, bill, tenant, and peso in one calm app. Built for boarding houses in the Philippines.",
    start_url: "/",
    display: "browser",
    background_color: brand.ground,
    theme_color: brand.ground,
    icons: [
      {
        // app/icon.png is served by Next at /icon.png (48×48 favicon).
        src: "/icon.png",
        sizes: "48x48",
        type: "image/png",
      },
      {
        // app/apple-icon.png keeps the full-resolution artwork (512×512).
        src: "/apple-icon.png",
        sizes: "512x512",
        type: "image/png",
      },
    ],
  };
}
