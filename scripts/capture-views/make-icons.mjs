// Renders the StayNa mark (a door in a room) to the PNGs the three surfaces
// need. Run after changing the mark:  node make-icons.mjs
// Then, in app/:  dart run flutter_launcher_icons && dart run flutter_native_splash:create
import { chromium } from "playwright-core";
import path from "node:path";
import { fileURLToPath } from "node:url";

const repo = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const INK = "#111114";
const BUTTER = "#FFD84D";
const door = `<path d="M37 98V58a23 23 0 0 1 46 0v40z" fill="${BUTTER}"/><circle cx="71" cy="74" r="5.5" fill="${INK}"/>`;

// `inner` is drawn in the mark's own 120-unit box, scaled about its centre.
const svg = (inner, scale = 1) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120"><g transform="translate(60 60) scale(${scale}) translate(-60 -60)">${inner}</g></svg>`;

const mark = `<rect width="120" height="120" rx="34" fill="${INK}"/>${door}`;
const targets = [
  // Launcher: full-bleed ink square (the OS applies its own mask).
  ["app/assets/logo/icon_master.png", 1024, svg(`<rect width="120" height="120" fill="${INK}"/>${door}`)],
  // Android adaptive foreground: the door alone, inside the 66/108 safe zone.
  ["app/assets/logo/icon_foreground.png", 1024, svg(door, 0.72)],
  // Native splash: the rounded mark with room for Android 12's circular mask.
  ["app/assets/logo/stayna_logo.png", 1152, svg(mark, 0.5)],
  ["admin/app/icon.png", 512, svg(mark)],
  ["admin/app/apple-icon.png", 180, svg(`<rect width="120" height="120" fill="${INK}"/>${door}`)],
  ["web/app/icon.png", 512, svg(mark)],
  ["web/app/apple-icon.png", 180, svg(`<rect width="120" height="120" fill="${INK}"/>${door}`)],
];

const browser = await chromium.launch({ channel: "chrome" });
const page = await browser.newPage();
for (const [file, size, markup] of targets) {
  await page.setViewportSize({ width: size, height: size });
  await page.setContent(
    `<style>html,body{margin:0;background:transparent}svg{display:block;width:${size}px;height:${size}px}</style>${markup}`,
  );
  await page.screenshot({ path: path.join(repo, file), omitBackground: true });
  console.log("✓", file);
}
await browser.close();
