# NetMirror Cookie Sync

Auto-refreshes and rotates the NetMirror session cookie on GitHub Actions every 30 minutes.

## What it does

Runs on GitHub Actions every 30 minutes:

1. Checks if the existing cookie is still valid (more than 30 minutes remaining)
2. If cookie needs refresh: fetches the ad verification hash
3. Registers the click via browser automation (Playwright)
4. Polls `verify2.php` until `All Done`
5. Grabs the `t_hash_t` cookie and validates it live
6. Saves it to `active_cookie.txt` and pushes back to the repo
7. Creates a GitHub Release with `active_cookie.txt` as a downloadable asset

## Files

| File | Purpose |
|------|---------|
| `sync.sh` | The sync script (bash) |
| `active_cookie.txt` | Latest valid cookie |
| `.github/workflows/sync.yml` | Scheduled GitHub Actions workflow (every 30 minutes) |

## Run locally

```bash
chmod +x sync.sh
./sync.sh
```

## Schedule

Triggered every 30 minutes via `schedule` cron, or manually from the Actions tab with `workflow_dispatch`.

## Schedule timing

The skill runs every 30 minutes (`*/30 * * * *`) via GitHub Actions schedule, ensuring the cookie is always fresh before it expires.