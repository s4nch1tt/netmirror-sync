# NetMirror Cookie Sync

Auto-refreshes and rotates the NetMirror session cookie via GitHub Actions triggered by cron-job.org every 30 minutes.

## What it does

Runs on GitHub Actions (triggered by external cron every 30 minutes):

1. Checks if the existing cookie is still valid (more than 30 minutes remaining)
2. If cookie needs refresh: fetches the ad verification hash via Playwright stealth browser
3. Registers the click via browser automation (Playwright + stealth mode for Cloudflare bypass)
4. Polls `verify2.php` until `All Done`
5. Grabs the `t_hash_t` cookie and validates it live
6. Saves it to `active_cookie.txt` and pushes back to the repo
7. Creates a GitHub Release with `active_cookie.txt` as a downloadable asset

## Automation Setup

Cookie sync is triggered by **cron-job.org** sending a `POST` to the GitHub Actions `workflow_dispatch` API every 30 minutes:

```
https://api.github.com/repos/s4nch1tt/netmirror-sync/actions/workflows/sync.yml/dispatches
```

This bypasses GitHub Actions' native `schedule` cron, which can be unreliable.

## Files

| File | Purpose |
|------|---------|
| `sync.sh` | The sync script (bash) with Playwright stealth mode |
| `active_cookie.txt` | Latest valid cookie with expiry timestamp |
| `.github/workflows/sync.yml` | Main sync workflow (triggered by cron-job.org webhook) |
| `.github/workflows/test-sync.yml` | Test workflow for manual verification |

## Run locally

```bash
chmod +x sync.sh
./sync.sh
```

## Cookie Refresh Logic

- Cookie expires after **4 hours** from generation
- Script refreshes when **≤30 minutes** remain before expiry
- New cookie gets a fresh 4-hour expiry timestamp

## Current Cookie

| Field | Value |
|-------|-------|
| Generated | 2026-12-15T12:51:01Z |
| Expires | 2026-12-15T16:51:01Z |
| Time remaining | ~4 hours |

## Troubleshooting

- **Cloudflare block**: Playwright stealth mode is enabled to bypass bot detection on GitHub Actions runners
- **No addhash found**: The site may be serving a different page to runner IPs — check net89.cc HTML structure
- **Manual trigger**: Use the "Run workflow" button on the Actions tab for either `Cookie Sync` or `Test Cookie Sync`
