#!/usr/bin/env bash
set -euo pipefail

DOMAIN="net89.cc"
UA="Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 /OS.Gatu v3.0"
APP_PKG="app.netmirror.netmirrornew"
COOKIE_FILE="active_cookie.txt"
MIN_REMAINING_MINUTES=30  # Refresh if less than 30 minutes remaining

log(){ printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }
err(){ printf '[%s] ERROR: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >&2; }

have_cmd(){ command -v "$1" >/dev/null 2>&1; }

curl_get(){
  curl -k -s -L --max-time 15 --compressed \
    -A "$UA" \
    -H "X-Requested-With: $APP_PKG" \
    -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
    "$@"
}

extract_val(){
  echo "$1" | grep -o "$2" | head -1 | sed -E "s/.*=//;s/[\"']//g;s/ //g"
}

ensure_playwright(){
  if python3 -c "import playwright" 2>/dev/null; then
    return 0
  fi
  log "installing playwright"
  pip install playwright playwright-stealth 2>/dev/null || true
  python3 -c "import playwright" 2>/dev/null || {
    err "playwright install failed"
    return 1
  }
  return 0
}

register_click_browser(){
  local url="$1"
  log "registering click via browser"
  ensure_playwright || return 1

  python3 - "$url" << 'PYEOF'
import sys, time
from playwright.sync_api import sync_playwright
try:
    from playwright_stealth import Stealth
    HAS_STEALTH = True
except Exception:
    HAS_STEALTH = False
url = sys.argv[1]
ua = "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 /OS.Gatu v3.0"
with sync_playwright() as p:
    browser = p.chromium.launch(headless=True, args=["--no-sandbox","--disable-setuid-sandbox","--disable-dev-shm-usage","--disable-blink-features=AutomationControlled"])
    context = browser.new_context(user_agent=ua)
    page = context.new_page()
    if HAS_STEALTH:
        try:
            Stealth().apply_stealth_sync(page)
        except Exception:
            pass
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
}

# Check if existing cookie is still valid (more than MIN_REMAINING_MINUTES left)
check_existing_cookie(){
  if [ ! -f "$COOKIE_FILE" ]; then
    log "no existing cookie file, will perform full sync"
    return 1
  fi

  local expiry_line
  expiry_line=$(grep -E '^cookie_expiry_time=' "$COOKIE_FILE" 2>/dev/null || true)
  if [ -z "$expiry_line" ]; then
    err "no expiry found in cookie file, will re-sync"
    return 1
  fi

  local expiry_value="${expiry_line#*=}"
  local expiry_epoch
  expiry_epoch=$(date -d "$expiry_value" +%s 2>/dev/null || echo 0)

  if [ -z "$expiry_epoch" ] || [ "$expiry_epoch" -eq 0 ]; then
    err "could not parse expiry timestamp, will re-sync"
    return 1
  fi

  local now_utc
  now_utc=$(date -u +%s)
  local remaining=$(( expiry_epoch - now_utc ))

  if [ "$remaining" -gt "$((MIN_REMAINING_MINUTES * 60))" ]; then
    log "cookie still valid with ${remaining} seconds remaining, skipping sync"
    return 0
  fi

  log "cookie expires soon (${remaining} seconds remaining), will re-sync"
  return 1
}

sync_attempt(){
  local html addhash vsite qury userver_url body verified i check

  log "fetching home page"
  html="$(curl_get "https://$DOMAIN/mobile/home?app=1")" || { err "home page fetch failed"; return 1; }
  [ -z "$html" ] && { err "empty home page response"; return 1; }

  addhash="$(extract_val "$html" 'data-addhash=["'"'"'][^"'"'"']*["'"'"']')"
  [ -z "$addhash" ] && { err "no addhash found"; return 1; }
  log "extracted addhash"

  vsite="$(extract_val "$html" "var Vsite2 *= *[\"'][^\"']*[\"']")"
  [ -z "$vsite" ] && vsite="userver"
  qury="$(extract_val "$html" "var Qury *= *[\"'][^\"']*[\"']")"
  [ -z "$qury" ] && qury="ffr455"
  log "Vsite=$vsite Qury=$qury"

  userver_url="https://$vsite.$DOMAIN/?$qury=$addhash&a=y&t=$(date +%s)"
  log "registering click via browser"
  curl_get -H "Referer: https://$DOMAIN/" "$userver_url" >/dev/null 2>&1 || true
  register_click_browser "$userver_url" || {
    err "browser click registration failed, proceeding anyway"
  }

  verified=""
  for i in $(seq 1 25); do
    body="$(curl -k -s -L --max-time 15 -D - --compressed -X POST -H "Content-Type: application/x-www-form-urlencoded" -H "X-Requested-With: XMLHttpRequest" -H "Referer: https://$DOMAIN/mobile/home?app=1" -A "$UA" -d "verify=$addhash" "https://$DOMAIN/mobile/verify2.php")"
    if echo "$body" | grep -q "All Done"; then
      verified="$(echo "$body" | grep -oi 'Set-Cookie: *[^;]*t_hash_t=[^;]*' | head -1 | sed -E 's/.*t_hash_t=/t_hash_t=/;s/;.*//')"
      [ -z "$verified" ] && verified="$(echo "$body" | grep -oi 't_hash_t=[^; ]*' | head -1)"
      break
    fi
    sleep 2
  done

  [ -z "$verified" ] && { err "cookie not obtained after 25 polls"; return 1; }
  log "cookie candidate obtained"

  check="$(curl_get -H "Cookie: $verified" "https://$DOMAIN/mobile/home?app=1")"
  if echo "$check" | grep -q "data-addhash" || [ "${#check}" -le 5000 ]; then
    err "cookie failed live validation"
    return 1
  fi

  verified_decoded="$(python3 -c "import urllib.parse,sys; print(urllib.parse.unquote('$verified'))" 2>/dev/null || echo "$verified")"
  gen_time_utc="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  exp_time_utc="$(date -u -d '+4 hours' +%Y-%m-%dT%H:%M:%SZ)"
  gen_time_ist="$(TZ='Asia/Kolkata' date +'%Y-%m-%d %H:%M:%S')"
  exp_time_ist="$(TZ='Asia/Kolkata' date -d '+4 hours' +'%Y-%m-%d %H:%M:%S')"
  now_utc="$(date -u +'%Y-%m-%d %H:%M:%S')"
  now_ist="$(TZ='Asia/Kolkata' date +'%Y-%m-%d %H:%M:%S')"
  remaining_min=$(( ($(date -d "$exp_time_utc" +%s) - $(date -u +%s)) / 60 ))

  {
    printf 'cookie=%s\n' "$verified_decoded"
    printf 'cookie_gen_time=%s\n' "$gen_time_utc"
    printf 'cookie_expiry_time=%s\n' "$exp_time_utc"
    printf '# Status: Cookie is still valid, not expired yet\n'
    printf '# Current time (IST): %s\n' "$gen_time_ist"
    printf '# Cookie expires (IST): %s\n' "$exp_time_ist"
    printf '# Time remaining: ~%d minutes\n' "$remaining_min"
  } > "$COOKIE_FILE"

  log "cookie saved to $COOKIE_FILE (gen=$gen_time_utc exp=$exp_time_utc)"
  return 0
}

update_readme(){
  if [ ! -f "$COOKIE_FILE" ]; then
    return 0
  fi

  local gen_time_utc
  gen_time_utc=$(grep '^cookie_gen_time=' "$COOKIE_FILE" 2>/dev/null | cut -d= -f2)
  local exp_time_utc
  exp_time_utc=$(grep '^cookie_expiry_time=' "$COOKIE_FILE" 2>/dev/null | cut -d= -f2)

  if [ -z "$gen_time_utc" ] || [ -z "$exp_time_utc" ]; then
    return 0
  fi

  local gen_time_ist exp_time_ist now_ist
  gen_time_ist=$(TZ='Asia/Kolkata' date -d "$gen_time_utc" +'%Y-%m-%d %H:%M:%S IST')
  exp_time_ist=$(TZ='Asia/Kolkata' date -d "$exp_time_utc" +'%Y-%m-%d %H:%M:%S IST')
  now_ist=$(TZ='Asia/Kolkata' date +'%Y-%m-%d %H:%M:%S IST')

  # Next auto-refresh time = expiry - 30 minutes
  local exp_epoch refresh_epoch refresh_time_ist
  exp_epoch=$(date -d "$exp_time_utc" +%s 2>/dev/null || echo 0)
  refresh_epoch=$((exp_epoch - 1800))
  refresh_time_ist=$(TZ='Asia/Kolkata' date -d "@$refresh_epoch" +'%Y-%m-%d %H:%M:%S IST' 2>/dev/null)

  # Time remaining
  local now_epoch remaining remaining_min
  now_epoch=$(date -u +%s)
  remaining=$((exp_epoch - now_epoch))
  remaining_min=$((remaining / 60))

  # Status
  local status="Valid"
  if [ "$remaining" -le 0 ]; then
    status="Expired"
  elif [ "$remaining" -le 1800 ]; then
    status="Expiring Soon"
  fi

  # Build README section
  cat > /tmp/cookie_status.txt << EOF
## 📊 Current Cookie Status

| Field | Value |
|-------|-------|
| 🕒 Last Sync (IST) | $now_ist |
| 🍪 Cookie Generated (IST) | $gen_time_ist |
| ⏰ Cookie Expires (IST) | $exp_time_ist |
| 🔄 Next Auto-Refresh (IST) | $refresh_time_ist |
| ⏳ Time Remaining | ~$remaining_min minutes |
| ✅ Status | $status |

EOF

  # Replace section between markers in README.md
  if grep -q "<!-- COOKIE_STATUS_START -->" README.md 2>/dev/null; then
    awk '
    /<!-- COOKIE_STATUS_START -->/ { print; system("cat /tmp/cookie_status.txt"); skip=1; next }
    /<!-- COOKIE_STATUS_END -->/ { skip=0; print; next }
    skip==0 { print }
    ' README.md > /tmp/README_new.md && mv /tmp/README_new.md README.md
  fi
}

main(){
  log "sync starting domain=$DOMAIN"

  # Check if existing cookie is still valid
  if check_existing_cookie; then
    log "cookie is still valid, skipping sync"
    update_readme
    git add README.md 2>/dev/null || true
    if ! git diff --cached --quiet 2>/dev/null; then
      git commit -m "docs: update cookie status in README" 2>/dev/null || true
      git push 2>/dev/null || true
    fi
    return 0
  fi

  local attempt max_attempts=3
  for attempt in $(seq 1 "$max_attempts"); do
    log "attempt $attempt/$max_attempts"
    if sync_attempt; then
      git config user.name "github-actions[bot]" 2>/dev/null || true
      git config user.email "github-actions[bot]@users.noreply.github.com" 2>/dev/null || true

      git add "$COOKIE_FILE"

      # Check if there are changes to commit
      if git diff --cached --quiet; then
        log "no changes to commit, cookie already up to date"
        update_readme
        git add README.md 2>/dev/null || true
        if ! git diff --cached --quiet 2>/dev/null; then
          git commit -m "docs: update cookie status in README" 2>/dev/null || true
          git push 2>/dev/null || true
        fi
        return 0
      fi

      if ! git commit -m "chore: sync netmirror cookie" 2>&1; then
        err "git commit failed"
        return 1
      fi

      if ! git push; then
        err "git push failed - cookie not persisted!"
        return 1
      fi

      update_readme
      git add README.md 2>/dev/null || true
      if ! git diff --cached --quiet 2>/dev/null; then
        git commit -m "docs: update cookie status in README" 2>&1 || true
        git push 2>&1 || true
      fi

      log "sync complete - cookie saved and pushed"
      return 0
    fi
    err "attempt $attempt failed"
    [ "$attempt" -lt "$max_attempts" ] && sleep 10
  done

  err "all attempts failed"
  return 1
}

main "$@"