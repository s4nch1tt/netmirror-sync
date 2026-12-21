#!/usr/bin/env bash
set -euo pipefail

COOKIE_FILE="active_cookie.txt"
GEN_SCRIPT="scripts/gen_cookie.mjs"

log(){ printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }
err(){ printf '[%s] ERROR: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >&2; }

main(){
  log "sync starting"

  # Refresh the session cookie dynamically via the verify.php scraper flow.
  # gen_cookie.mjs respects the cache: it only fetches a fresh t_hash_t when
  # the stored cookie is missing or within 30 minutes of expiry.
  if [ ! -f "$GEN_SCRIPT" ]; then
    err "cookie generator not found: $GEN_SCRIPT"
    return 1
  fi
  node "$GEN_SCRIPT"

  git config user.name "github-actions[bot]" 2>/dev/null || true
  git config user.email "github-actions[bot]@users.noreply.github.com" 2>/dev/null || true

  git add "$COOKIE_FILE"

  # Check if there are changes to commit
  if git diff --cached --quiet; then
    log "no changes to commit, cookie already up to date"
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

  log "sync complete - cookie saved and pushed"

  # Create GitHub Release with the new cookie (only when a new cookie was synced)
  if [ -n "${GH_TOKEN:-}" ] && [ -f create_release.py ]; then
    TAG="cookie-$(date +%Y%m%d-%H%M%S)"
    COOKIE_VAL="$(sed -n 's/^cookie=//p' "$COOKIE_FILE" | head -n 1)"
    GEN_TIME="$(sed -n 's/^cookie_gen_time=//p' "$COOKIE_FILE" | head -n 1)"
    EXP_TIME="$(sed -n 's/^cookie_expiry_time=//p' "$COOKIE_FILE" | head -n 1)"
    python3 create_release.py "$COOKIE_VAL" "$GEN_TIME" "$EXP_TIME" "$TAG" "Cookie Sync $(date -u +'%Y-%m-%d %H:%M UTC')" "$GH_TOKEN" || {
      err "release creation failed (non-fatal); cookie is synced"
    }
  fi

  return 0
}

main "$@"
