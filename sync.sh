#!/usr/bin/env bash
set -uo pipefail
DOMAIN="${NM_DOMAIN:-net89.cc}"
UA="Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 /OS.Gatu v3.0"
APP_PKG="app.netmirror.netmirrornew"
COOKIE_FILE="active_cookie.txt"
LOG_PREFIX="[netmirror]"
log(){ printf '%s %s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$LOG_PREFIX" "$*"; }
err(){ printf '%s %s ERROR: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$LOG_PREFIX" "$*" >&2; }
have_cmd(){ command -v "$1" >/dev/null 2>&1; }
curl_get(){ curl -k -s -L --max-time 15 --compressed -A "$UA" -H "X-Requested-With: $APP_PKG" -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" "$@"; }
extract_val(){ echo "$1" | grep -o "$2" | head -1 | sed -E "s/.*=//;s/[\"']//g;s/ //g"; }
ensure_playwright(){
  if python3 -c "import playwright" 2>/dev/null; then return 0; fi
  log "installing playwright (first run)"
  python3 -m pip install --quiet playwright playwright-stealth 2>/dev/null || pip install playwright playwright-stealth 2>/dev/null || true
  python3 -c "import playwright" 2>/dev/null || { err "playwright install failed"; return 1; }
  return 0
}
register_click_browser(){
  local url="$1"
  log "registering click via browser (Cloudflare bypass)"
  ensure_playwright || return 1
  if ! have_cmd python3; then err "python3 not found; cannot run browser bypass"; return 1; fi
  python3 - "$url" << 'PYEOF'
import sys, time
from playwright.sync_api import sync_playwright
url = sys.argv[1]
ua = "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 /OS.Gatu v3.0"
with sync_playwright() as p:
    browser = p.chromium.launch(headless=True, args=["--no-sandbox","--disable-setuid-sandbox","--disable-dev-shm-usage","--disable-blink-features=AutomationControlled"])
    context = browser.new_context(user_agent=ua)
    page = context.new_page()
    try:
        page.goto(url, wait_until="commit", timeout=15000)
    except Exception:
        pass
    for _ in range(15):
        time.sleep(1)
        try:
            title = page.title()
            if title and "Just a moment" not in title:
                print("PASSED:" + title)
                browser.close()
                sys.exit(0)
        except Exception:
            pass
    browser.close()
    sys.exit(1)
PYEOF
  local rc=$?
  if [ $rc -eq 0 ]; then log "browser click registration passed"; return 0; else err "browser click registration failed"; return 1; fi
}
sync_attempt(){
  local html addhash vsite qury userver_url body verified i check cookie_line effective_domain
  log "fetching home page"
  html="$(curl_get -D /tmp/netmirror_headers.txt -o /tmp/netmirror_body.html "https://$DOMAIN/mobile/home?app=1" --write-out "%{url_effective}" 2>/dev/null)" || { err "home page fetch failed"; return 1; }
  [ -z "$html" ] && { err "empty home page response"; return 1; }
  effective_domain="$(echo "$html" | grep -o 'https://[^/]*/' | head -1 | sed 's|https://||;s|/||')"
  [ -z "$effective_domain" ] && effective_domain="$DOMAIN"
  log "effective domain: $effective_domain"
  addhash="$(extract_val "$(cat /tmp/netmirror_body.html)" 'data-addhash=["'"'"'][^"'"'"']*["'"'"']')"
  [ -z "$addhash" ] && { err "no addhash found"; return 1; }
  log "extracted addhash"
  vsite="$(extract_val "$(cat /tmp/netmirror_body.html)" "var Vsite2 *= *[\"'][^\"']*[\"']")"; [ -z "$vsite" ] && vsite="userver"
  qury="$(extract_val "$(cat /tmp/netmirror_body.html)" "var Qury *= *[\"'][^\"']*[\"']")"; [ -z "$qury" ] && qury="ffr455"
  log "endpoint config Vsite=$vsite Qury=$qury"
  userver_url="https://$vsite.$effective_domain/?$qury=$addhash&a=y&t=$(date +%s)"
  log "registering click with userver"
  curl_get -H "Referer: https://$effective_domain/" "$userver_url" >/dev/null 2>&1 || true
  register_click_browser "$userver_url" || true
  verified=""
  for i in $(seq 1 25); do
    body="$(curl -k -s -L --max-time 15 -D - -X POST -H "Content-Type: application/x-www-form-urlencoded" -H "X-Requested-With: XMLHttpRequest" -H "Referer: https://$effective_domain/mobile/home?app=1" -A "$UA" -d "verify=$addhash" "https://$effective_domain/mobile/verify2.php")"
    if echo "$body" | grep -q "All Done"; then
      cookie_line="$(echo "$body" | grep -oi 'Set-Cookie: [^;]*' | head -1)"
      if [ -n "$cookie_line" ]; then
        verified="$(echo "$cookie_line" | sed 's/Set-Cookie: //;s/;.*//')"
      else
        verified="$(echo "$body" | grep -oi 't_hash_t=[^; ]*' | head -1)"
      fi
      break
    fi
    sleep 2
  done
  [ -z "$verified" ] && { err "cookie not obtained after 25 polls"; return 1; }
  log "cookie candidate obtained"
  check="$(curl_get -H "Cookie: $verified" "https://$effective_domain/mobile/home?app=1")"
  if echo "$check" | grep -q "data-addhash" || [ "${#check}" -le 5000 ]; then err "cookie failed live validation"; return 1; fi
  printf '%s\n' "$verified" > "$COOKIE_FILE"
  log "cookie saved to $COOKIE_FILE"
  return 0
}
main(){
  log "sync starting domain=$DOMAIN"
  local attempt max_attempts=3
  for attempt in $(seq 1 "$max_attempts"); do
    log "attempt $attempt/$max_attempts"
    if sync_attempt; then
      git config user.name "github-actions[bot]" 2>/dev/null || true
      git config user.email "github-actions[bot]@users.noreply.github.com" 2>/dev/null || true
      git add "$COOKIE_FILE" && git commit -m "chore: sync netmirror cookie" && git push || log "commit/push skipped"
      log "sync complete"
      return 0
    fi
    err "attempt $attempt failed"
    [ "$attempt" -lt "$max_attempts" ] && sleep 5
  done
  err "all attempts failed"
  return 1
}
main "$@"
