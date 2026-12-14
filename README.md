# NetMirror Cookie Sync

Auto-refreshes and rotates the NetMirror session cookie on GitHub Actions every 5 minutes. No Firebase. No Python. Just shell.

## What it does

Runs on GitHub Actions every 5 minutes:

1. Checks if existing cookie is still valid (more than 30 minutes remaining)
2. If cookie needs refresh: hits net89.cc and pulls the ad verification hash
3. Registers the click and polls `verify2.php` until `All Done`
4. Grabs the `t_hash_t` cookie and validates it live
5. Saves it to `active_cookie.txt` and pushes back to the repo

## Files

| File | Purpose |
|------|---------|
| `sync.sh` | The sync script (bash) |
| `active_cookie.txt` | Latest valid cookie |
| `.github/workflows/sync.yml` | Scheduled GitHub Actions workflow (every 5 minutes) |

## Run locally

```bash
chmod +x sync.sh
./sync.sh
```

## Schedule

Triggered every 5 minutes via `schedule` cron, or manually from the Actions tab with `workflow_dispatch`.

## Schedule timing

The skill runs every 5 minutes (`*/5 * * * *`) via GitHub Actions schedule, ensuring the cookie is always fresh before it expires.