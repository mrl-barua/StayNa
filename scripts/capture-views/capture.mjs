// Regenerates docs/views screenshots. See README.md for prerequisites.
//
//   node capture.mjs app [--only <substring>] [--out <dir>]
//   node capture.mjs web
//   node capture.mjs admin
//
// Uses the installed Chrome (playwright-core, no browser download).
import { chromium } from "playwright-core";
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(here, "../..");
const args = process.argv.slice(2);
const surface = args[0];
const flag = (name) => {
  const i = args.indexOf(name);
  return i === -1 ? undefined : args[i + 1];
};
const only = flag("--only");
const outRoot = path.resolve(flag("--out") ?? path.join(repo, "docs/views"));

const API = process.env.API_URL ?? "http://127.0.0.1:3001";
const OWNER = { email: "owner@example.com", password: process.env.OWNER_PASSWORD ?? "owner12345" };
const TENANT = { email: "tenant@example.com", password: process.env.TENANT_PASSWORD ?? "tenant12345" };
const ADMIN = { email: process.env.ADMIN_EMAIL ?? "admin@example.com", password: process.env.ADMIN_PASSWORD };

// The backend's dev CORS allowlist is http://localhost:3003.
const APP_PORT = 3003;
const TOUR_SCREENS = ["o_payments", "o_rooms", "o_tickets", "t_bills", "t_my_room", "t_tickets"];

const save = async (page, file, opts = {}) => {
  const target = path.join(outRoot, file);
  fs.mkdirSync(path.dirname(target), { recursive: true });
  await page.screenshot({ path: target, ...opts });
  console.log("  ✓", file);
};

/** Static server for app/build/web with an index.html fallback. */
function serveApp() {
  const root = path.join(repo, "app/build/web");
  if (!fs.existsSync(path.join(root, "index.html"))) {
    throw new Error("app/build/web is missing — run the flutter build in README.md first");
  }
  const types = { ".html": "text/html", ".js": "text/javascript", ".mjs": "text/javascript", ".json": "application/json", ".wasm": "application/wasm", ".png": "image/png", ".ttf": "font/ttf", ".otf": "font/otf", ".css": "text/css", ".svg": "image/svg+xml" };
  const server = http.createServer((req, res) => {
    const rel = decodeURIComponent(new URL(req.url, "http://x").pathname);
    let file = path.join(root, rel);
    if (!file.startsWith(root) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
      file = path.join(root, "index.html");
    }
    res.writeHead(200, { "content-type": types[path.extname(file)] ?? "application/octet-stream" });
    fs.createReadStream(file).pipe(res);
  });
  return new Promise((resolve) => server.listen(APP_PORT, "localhost", () => resolve(server)));
}

/** Flutter web paints to a canvas; wait for the engine, then for the frame to settle. */
async function settle(page, ms = 1500) {
  await page.waitForSelector("flutter-view, flt-glass-pane", { timeout: 60000 });
  await page.waitForLoadState("networkidle").catch(() => {});
  await page.waitForTimeout(ms);
}

async function openApp(page, route) {
  await page.goto(`http://localhost:${APP_PORT}/#${route}`);
  // The hash alone does not reload the app when only the fragment changes.
  await page.reload();
  await settle(page);
}

async function appLogin(page, creds) {
  await openApp(page, "/login");
  // Turn on the semantics tree so the text fields exist as real inputs.
  await page.evaluate(() => document.querySelector("flt-semantics-placeholder")?.click());
  await page.waitForTimeout(600);
  const inputs = page.locator("flt-semantics-host input");
  await inputs.nth(0).click();
  await page.keyboard.type(creds.email);
  await inputs.nth(1).click();
  await page.keyboard.type(creds.password);
  await page.keyboard.press("Enter");
  await page.waitForFunction(() => !location.hash.includes("/login"), null, { timeout: 30000 });
  await settle(page);
}

async function userId(creds) {
  const res = await fetch(`${API}/v1/auth/login`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(creds),
  });
  if (!res.ok) throw new Error(`login failed for ${creds.email}: ${res.status}`);
  return (await res.json()).user.id;
}

async function captureApp(browser) {
  const manifest = JSON.parse(fs.readFileSync(path.join(repo, "docs/views/app/_screen-text.json"), "utf8"));
  // Route-only shots. Menus, sheets and error states need interaction and are
  // not automated: shortcut — add a `steps` hook here when they are needed.
  const skip = /(04-login-error|05-unknown-route|05-auth-error|10b-|13b-|25b-)/;
  const shots = Object.entries(manifest)
    .filter(([file]) => !skip.test(file) && (!only || file.includes(only)))
    .map(([file, v]) => ({ file, route: v.route }));
  const server = await serveApp();
  try {
    for (const group of ["00-auth", "tenant", "owner"]) {
      for (const dark of [false, true]) {
        const list = shots.filter((s) => s.file.startsWith(group) && s.file.includes("-dark") === dark);
        if (!list.length) continue;
        const ctx = await browser.newContext({
          viewport: { width: 412, height: 915 },
          deviceScaleFactor: 2,
          colorScheme: dark ? "dark" : "light",
        });
        const page = await ctx.newPage();
        const creds = group === "tenant" ? TENANT : group === "owner" ? OWNER : null;
        if (creds) {
          const uid = await userId(creds);
          await appLogin(page, creds);
          await page.evaluate(
            ([uid, screens]) => screens.forEach((s) => localStorage.setItem(`flutter.tour_seen_${uid}_${s}`, "true")),
            [uid, TOUR_SCREENS],
          );
          for (const shot of list) {
            const tour = shot.file.includes("onboarding-tour");
            if (tour) {
              await page.evaluate((uid) => Object.keys(localStorage).filter((k) => k.startsWith(`flutter.tour_seen_${uid}_`)).forEach((k) => localStorage.removeItem(k)), uid);
            }
            await openApp(page, shot.route);
            if (tour) await page.waitForTimeout(1500);
            await save(page, `app/${shot.file}`);
          }
        } else {
          for (const shot of list) {
            await openApp(page, shot.route);
            await save(page, `app/${shot.file}`);
          }
        }
        await ctx.close();
      }
    }
  } finally {
    server.close();
  }
}

async function captureWeb(browser) {
  const base = process.env.WEB_URL ?? "http://localhost:3002";
  const pages = [["01-home", "/"], ["02-download", "/download"], ["03-privacy", "/privacy"], ["04-terms", "/terms"]];
  for (const [name, width] of [["desktop", 1440], ["mobile", 390]]) {
    const ctx = await browser.newContext({ viewport: { width, height: 900 }, deviceScaleFactor: 1, reducedMotion: "reduce" });
    const page = await ctx.newPage();
    for (const [file, route] of pages) {
      if (only && !file.includes(only)) continue;
      await page.goto(base + route, { waitUntil: "networkidle" });
      await save(page, `web/${file}-${name}.png`, { fullPage: true });
      if (file === "01-home" && name === "desktop") {
        await save(page, "web/01-home-hero-viewport.png");
        await page.locator("form button[type=submit]").first().click();
        await page.waitForTimeout(400);
        await save(page, "web/05-waitlist-form-validation.png", { clip: await page.locator("form").first().boundingBox() });
      }
    }
    await ctx.close();
  }
}

async function captureAdmin(browser) {
  if (!ADMIN.password) throw new Error("set ADMIN_PASSWORD (and ADMIN_EMAIL if not admin@example.com)");
  const base = process.env.ADMIN_URL ?? "http://localhost:3000";
  const pages = [["03-owners-dashboard", "/owners"], ["16-access-requests", "/waitlist"], ["17-invite-lookup-empty", "/invites"], ["19-audit-log", "/audit-logs"], ["20-admins", "/admins"]];
  const variants = [
    { suffix: "", width: 1440, scheme: "light" },
    { suffix: "-dark", width: 1440, scheme: "dark", just: ["03-owners-dashboard"] },
    { suffix: "-mobile", width: 390, scheme: "light", just: ["03-owners-dashboard"] },
  ];
  for (const v of variants) {
    const ctx = await browser.newContext({ viewport: { width: v.width, height: 900 }, colorScheme: v.scheme, reducedMotion: "reduce" });
    const page = await ctx.newPage();
    await page.goto(`${base}/login`, { waitUntil: "networkidle" });
    if (!v.suffix) await save(page, "admin/01-login.png");
    await page.locator("input[type=email]").fill(ADMIN.email);
    await page.locator("input[type=password]").fill(ADMIN.password);
    await page.locator("button[type=submit]").click();
    await page.waitForURL((u) => !u.pathname.startsWith("/login"));
    for (const [file, route] of pages) {
      if (v.just && !v.just.includes(file)) continue;
      if (only && !file.includes(only)) continue;
      await page.goto(base + route, { waitUntil: "networkidle" });
      await page.waitForTimeout(500);
      await save(page, `admin/${file}${v.suffix}.png`);
    }
    await ctx.close();
  }
}

const run = { app: captureApp, web: captureWeb, admin: captureAdmin }[surface];
if (!run) {
  console.error("usage: node capture.mjs <app|web|admin> [--only <substring>] [--out <dir>]");
  process.exit(1);
}
const browser = await chromium.launch({ channel: "chrome" });
try {
  await run(browser);
} finally {
  await browser.close();
}
