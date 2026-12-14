# NetMirror Cookie Sync

Auto-refreshes and rotates the NetMirror session cookie on GitHub Actions every 6 hours. No Firebase. No Python. Just shell.

## What it does

Runs on GitHub Actions every 6 hours:

1. Hits net89.cc and pulls the ad verification hash
2. Registers the click and polls `verify2.php` until `All Done`
3. Grabs the `t_hash_t` cookie and validates it live
4. Saves it to `active_cookie.txt`
5. Commits and pushes the updated cookie back to the repo

## Files

| File | Purpose |
|------|---------|
| `sync.sh` | The sync script (bash) |
| `active_cookie.txt` | Latest valid cookie |
| `.github/workflows/sync.yml` | Scheduled GitHub Actions workflow (every 6 hours) |

## Run locally

```bash
chmod +x sync.sh
./sync.sh
```

## Schedule

Triggered every 6 hours via `schedule` cron, or manually from the Actions tab with `workflow_dispatch`.

## Schedule timing

The skill runs every 5 minutes (`*/5 * * * *`) for testing, which means it runs every 5 minutes to ensure the cookie is always fresh before it expires.
