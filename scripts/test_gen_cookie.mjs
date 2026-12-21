#!/usr/bin/env node
/**
 * scripts/test_gen_cookie.mjs
 *
 * Test for the cookie generator. Runs the generator against a real verify
 * base (net89.cc) and asserts a t_hash_t cookie is obtained, plus unit checks
 * for the cookie-parsing / expiry helpers.
 *
 * Usage:
 *   node scripts/test_gen_cookie.mjs
 */

import assert from "node:assert/strict";
import {
  parseSetCookieTHashT,
  isCookieValid,
  ensureCookie,
} from "./gen_cookie.mjs";

let passed = 0;
const ok = (name) => {
  passed++;
  console.log(`ok - ${name}`);
};

// ---- Unit: parseSetCookieTHashT ----
{
  const h =
    "t_hash_t=abc123%3A%3Adef456; expires=Thu, 24-Dec-2026 12:00:00 GMT; path=/";
  assert.strictEqual(
    parseSetCookieTHashT(h),
    "abc123::def456",
    "decodes %3A%3A to ::"
  );
  ok("parseSetCookieTHashT decodes URL-encoded cookie");

  assert.strictEqual(parseSetCookieTHashT("set-cookie: other=x;"), null);
  ok("parseSetCookieTHashT returns null when no t_hash_t");

  assert.strictEqual(parseSetCookieTHashT(null), null);
  ok("parseSetCookieTHashT returns null for null header");
}

// ---- Unit: isCookieValid ----
{
  const now = Date.now();
  const future = new Date(now + 60 * 60 * 1000).toISOString(); // +1h
  const past = new Date(now - 60 * 60 * 1000).toISOString(); // -1h

  assert.ok(isCookieValid({ exp: future }), "cookie with 1h remaining is valid");
  ok("isCookieValid true when >30 min remain");

  assert.ok(!isCookieValid({ exp: past }), "expired cookie is invalid");
  ok("isCookieValid false when expired");

  assert.ok(!isCookieValid(null), "null cookie is invalid");
  ok("isCookieValid false for null");

  assert.ok(!isCookieValid({}), "cookie without exp is invalid");
  ok("isCookieValid false when exp missing");
}

// ---- Integration: run generator against a verify base ----
{
  // ensureCookie tries net89.cc then falls back to net52.cc, and asserts a
  // fresh t_hash_t is obtained whenever a refresh is needed.
  const tHashT = await ensureCookie();
  assert.ok(tHashT, "obtained a t_hash_t from a verify base");
  assert.ok(
    /^[0-9a-f]{32}::[0-9a-f]{32}::\d+::[a-z]+::[a-z0-9]+$/.test(tHashT),
    `t_hash_t matches expected format (got: ${tHashT})`
  );
  ok("generator obtains t_hash_t from a verify base (net89.cc -> net52.cc fallback)");

  // ensureCookie writes active_cookie.txt with a cookie= line
  const fs = await import("node:fs/promises");
  const content = await fs.readFile("active_cookie.txt", "utf8");
  const cookieLine = content.split("\n").find((l) => l.startsWith("cookie="));
  assert.ok(cookieLine, "active_cookie.txt contains a cookie= line");
  assert.ok(
    cookieLine.startsWith("cookie=t_hash_t="),
    `cookie value starts with t_hash_t= (got: ${cookieLine})`
  );
  assert.ok(
    /cookie_expiry_time=/.test(content),
    "active_cookie.txt contains cookie_expiry_time"
  );
  ok("ensureCookie writes active_cookie.txt in canonical format");
}

console.log(`\n${passed} tests passed`);
