#!/usr/bin/env node
/**
 * scripts/gen_cookie.mjs
 *
 * Dynamically generate a Netmirror session cookie (t_hash_t) via the scraper
 * API verify.php flow, instead of reusing a static active_cookie.txt.
 *
 * Flow (per base):
 *   POST <base>/verify.php
 *     Body:        g-recaptcha-response=<random uuid>
 *     Headers:     Content-Type: application/x-www-form-urlencoded
 *                  Origin: <base>
 *                  Referer: <base>/verify2
 *                  User-Agent: desktop Chrome
 *     redirect: manual, follow up to 3 hops (verify.php -> /home -> /verify2)
 *   Extract t_hash_t from the Set-Cookie response header.
 *
 * Cache / expiry:
 *   Reuses active_cookie.txt while > 60 minutes remain before expiry;
 *   otherwise fetches a fresh t_hash_t and rewrites active_cookie.txt.
 *
 * CLI:
 *   node scripts/gen_cookie.mjs          # refresh cookie if needed, write active_cookie.txt
 *   node scripts/gen_cookie.mjs --serve  # HTTP endpoint: GET /cookie -> {cookie, expiry, valid_for_minutes}
 */

import fs from "fs";
import http from "http";

const BASES = ["https://net89.cc", "https://net52.cc"];
const VERIFY_PATH = "/verify.php";
const COOKIE_FILE = "active_cookie.txt";
const REFRESH_MINUTES = 60; // refresh when <= 60 min remain before expiry
const COOKIE_TTL_HOURS = 4; // issued cookie lifetime (best-effort)

const UA =
  "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36";

const log = (m) => {
  const line = `[${new Date().toISOString()}] ${m}`;
  console.log(line);
  console.error(line); // stderr is reliably captured by GitHub Actions
};
const err = (m) => {
  const line = `[${new Date().toISOString()}] ERROR: ${m}`;
  console.error(line);
};

function iso(d = new Date()) {
  return d.toISOString().replace(/\.\d{3}Z$/, "Z");
}

function parseSetCookieTHashT(header) {
  if (!header) return null;
  const m = String(header).match(/t_hash_t=([^;]+)/);
  if (!m) return null;
  try {
    return decodeURIComponent(m[1]);
  } catch {
    return m[1];
  }
}

/** Follow up to maxHops manual redirects, collecting t_hash_t from Set-Cookie. */
async function followRedirects(base, resp, maxHops = 3) {
  let current = resp;
  let hops = 0;
  let tHashT = null;

  while (current.status >= 300 && current.status < 400 && hops < maxHops) {
    const sc = current.headers.get("set-cookie") || current.headers.get("Set-Cookie");
    const t = parseSetCookieTHashT(sc);
    if (t) tHashT = t;

    const location = current.headers.get("location");
    if (!location) break;

    const nextUrl = new URL(location, base).toString();
    log(`redirect hop ${hops + 1}: ${nextUrl}`);
    current = await fetch(nextUrl, {
      method: "GET",
      headers: {
        Origin: base,
        Referer: base + "/verify2",
        "User-Agent": UA,
      },
      redirect: "manual",
    });
    hops++;
  }

  const sc = current.headers.get("set-cookie") || current.headers.get("Set-Cookie");
  const t = parseSetCookieTHashT(sc);
  if (t) tHashT = t;

  return { tHashT, status: current.status, hops };
}

/** Fetch a fresh t_hash_t from a single verify base. */
async function generateCookie(base) {
  const uuid = crypto.randomUUID();
  const body = `g-recaptcha-response=${encodeURIComponent(uuid)}`;

  log(`POST ${base}/verify.php`);
  let resp;
  try {
    resp = await fetch(`${base}${VERIFY_PATH}`, {
      method: "POST",
      headers: {
        "Content-Type": "application/x-www-form-urlencoded",
        Origin: base,
        Referer: base + "/verify2",
        "User-Agent": UA,
      },
      body,
      redirect: "manual",
    });
  } catch (e) {
    err(`${base} request failed: ${e.message}`);
    return null;
  }

  const { tHashT, status, hops } = await followRedirects(base, resp, 3);
  if (!tHashT) {
    err(`${base}: no t_hash_t cookie found (status=${status}, hops=${hops})`);
    return null;
  }
  log(`${base}: obtained t_hash_t (${tHashT.length} chars) after ${hops} hop(s)`);
  return tHashT;
}

/** Read parsed fields from active_cookie.txt. */
function readCookieFile() {
  try {
    const txt = fs.readFileSync(COOKIE_FILE, "utf8");
    const out = {};
    for (const line of txt.split("\n")) {
      if (line.startsWith("cookie=")) out.cookie = line.slice("cookie=".length);
      else if (line.startsWith("cookie_gen_time=")) out.gen = line.slice("cookie_gen_time=".length);
      else if (line.startsWith("cookie_expiry_time=")) out.exp = line.slice("cookie_expiry_time=".length);
    }
    return out;
  } catch {
    return null;
  }
}

/** True when the cached cookie has more than REFRESH_MINUTES left. */
function isCookieValid(c) {
  if (!c || !c.exp) return false;
  const remainingSec = (new Date(c.exp).getTime() - Date.now()) / 1000;
  return remainingSec > REFRESH_MINUTES * 60;
}

function remainingMinutes(c) {
  if (!c || !c.exp) return 0;
  return Math.max(0, Math.round((new Date(c.exp).getTime() - Date.now()) / 60000));
}

/** Write active_cookie.txt in the repo's canonical format. */
function writeCookieFile(tHashT) {
  const gen = iso();
  const exp = iso(new Date(Date.now() + COOKIE_TTL_HOURS * 3600 * 1000));
  // IST = UTC + 5:30
  const IST_OFFSET_MS = 5 * 60 * 60 * 1000 + 30 * 60 * 1000;
  const toIST = (d) => {
    const dt = new Date(new Date(d).getTime() + IST_OFFSET_MS);
    const pad = (n) => String(n).padStart(2, "0");
    return `${dt.getUTCFullYear()}-${pad(dt.getUTCMonth() + 1)}-${pad(dt.getUTCDate())} ${pad(dt.getUTCHours())}:${pad(dt.getUTCMinutes())}:${pad(dt.getUTCSeconds())}`;
  };
  const remainingMin = Math.round(COOKIE_TTL_HOURS * 60);

  const content = [
    `cookie=t_hash_t=${tHashT}`,
    `cookie_gen_time=${gen}`,
    `cookie_expiry_time=${exp}`,
    "# Status: Cookie is still valid, not expired yet",
    `# Current time (IST): ${toIST(gen)}`,
    `# Cookie expires (IST): ${toIST(exp)}`,
    `# Time remaining: ~${remainingMin} minutes`,
    "",
  ].join("\n");

  fs.writeFileSync(COOKIE_FILE, content);
  log(`cookie saved to ${COOKIE_FILE} (gen=${gen} exp=${exp})`);
}

/** Ensure a valid cookie exists, fetching a fresh one when needed. */
async function ensureCookie() {
  const cached = readCookieFile();
  if (isCookieValid(cached)) {
    const bare = (cached.cookie || "").replace(/^t_hash_t=/, "");
    log(`cookie still valid with ~${remainingMinutes(cached)} minutes remaining, skipping generation`);
    return bare;
  }
  if (cached && !isCookieValid(cached)) {
    log("cached cookie expired or near expiry, refreshing");
  } else {
    log("no existing cookie file, generating fresh cookie");
  }

  let tHashT = null;
  let lastBase = null;
  for (const base of BASES) {
    lastBase = base;
    tHashT = await generateCookie(base);
    if (tHashT) break;
  }

  if (!tHashT) {
    err(`all verify bases failed (last tried: ${lastBase})`);
    process.exit(1);
  }

  writeCookieFile(tHashT);
  return tHashT;
}

/** HTTP endpoint: GET /cookie -> { cookie, expiry, valid_for_minutes } */
function startServer() {
  const port = Number(process.env.PORT || 8080);
  const server = http.createServer(async (req, res) => {
    const url = new URL(req.url || "/", "http://localhost");
    if (url.pathname !== "/cookie" || req.method !== "GET") {
      res.writeHead(404, { "Content-Type": "text/plain" });
      res.end("not found\n");
      return;
    }
    try {
      await ensureCookie();
    } catch (e) {
      err(`serve refresh failed: ${e.message}`);
    }
    const c = readCookieFile() || {};
    const payload = JSON.stringify({
      cookie: c.cookie || null,
      expiry: c.exp || null,
      valid_for_minutes: c.exp ? remainingMinutes({ exp: c.exp }) : 0,
    });
    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(payload + "\n");
  });
  server.listen(port, () => log(`HTTP endpoint listening on :${port} (GET /cookie)`));
}

async function main() {
  const serve = process.argv.includes("--serve");
  console.error("[GEN_COOKIE] main() started, serve=" + serve);
  if (serve) {
    startServer();
    return;
  }
  await ensureCookie();
}

if (import.meta.main) {
  main().catch((e) => {
    err(e.message);
    process.exit(1);
  });
}

export { generateCookie, followRedirects, readCookieFile, isCookieValid, writeCookieFile, ensureCookie, parseSetCookieTHashT };
