#!/usr/bin/env bash
set -uo pipefail
# NetMirror cookie sync (no Firebase) - stores cookie in repo file
DOMAIN="net89.cc"
UA="Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 /OS.Gatu v3.0"
APP_PKG="app.netmirror.netmirrornew"
COOKIE_FILE="active_cookie.txt"
log(){ printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }
err(){ printf '[%s] ERROR: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >&2; }
curl_base(){ curl -k -s -L --max-time 15 -A "$UA" -H "X-Requested-With: $APP_PKG" -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" "$@"; }
main(){
  log "sync starting"
  local html addhash vsite qury userver_url body verified i check
  log "fetching home page"
  html="$(curl_base "https://$DOMAIN/mobile/home?app=1")" || { err "home page fetch failed"; exit 1; }
  addhash="$(echo "$html" | grep -o 'data-addhash=["'"'"'][^"'"'"']*["'"'"']' | head -1 | sed "s/data-addhash=//;s/[\"']//g")"
  if [ -z "$addhash" ]; then err "no addhash found; exiting"; exit 0; fi
  log "got addhash"
  vsite="$(echo "$html" | grep -o "var Vsite2 *= *[\"'][^\"']*[\"']" | head -1 | sed "s/.*=//;s/[\"']//g;s/ //g")"; [ -z "$vsite" ] && vsite="userver"
  qury="$(echo "$html" | grep -o "var Qury *= *[\"'][^\"']*[\"']" | head -1 | sed "s/.*=//;s/[\"']//g;s/ //g")"; [ -z "$qury" ] && qury="ffr455"
  userver_url="https://$vsite.$DOMAIN/?$qury=$addhash&a=y&t=$(date +%s)"
  curl_base -H "Referer: https://$DOMAIN/" "$userver_url" >/dev/null 2>&1 || true
  verified=""
  for i in $(seq 1 25); do
    body="$(curl_base -X POST -H "Content-Type: application/x-www-form-urlencoded" -H "X-Requested-With: XMLHttpRequest" -H "Referer: https://$DOMAIN/mobile/home?app=1" -d "verify=$addhash" "https://$DOMAIN/mobile/verify2.php")"
    if echo "$body" | grep -q "All Done"; then
      verified="$(echo "$body" | grep -oi 't_hash_t=[^; ]*' | head -1)"
      [ -z "$verified" ] && verified="$(echo "$body" | grep -oi 'Set-Cookie: [^;]*' | head -1 | sed 's/Set-Cookie: //;s/;.*//')"
      break
    fi
    sleep 2
  done
  if [ -z "$verified" ]; then err "failed to obtain cookie after 25 polls"; exit 1; fi
  log "obtained cookie candidate"
  check="$(curl_base -H "Cookie: $verified" "https://$DOMAIN/mobile/home?app=1")"
  if echo "$check" | grep -q "data-addhash" || [ "${#check}" -le 5000 ]; then err "cookie failed validation"; exit 1; fi
  printf '%s\n' "$verified" > "$COOKIE_FILE"
  git config user.name "github-actions[bot]" 2>/dev/null || true
  git config user.email "github-actions[bot]@users.noreply.github.com" 2>/dev/null || true
  git add "$COOKIE_FILE" && git commit -m "chore: sync netmirror cookie" && git push || log "commit/push skipped"
  log "cookie saved to $COOKIE_FILE"
}
main "$@"
