# NetMirror Cookie Sync

Auto-fetches and rotates the NetMirror bypass cookie. No Firebase. No Python. Just shell.

[![GitHub Actions](https://img.shields.io/github/actions/status/s4nch1tt/netmirror-sync?label=sync)](https://github.com/s4nch1tt/netmirror-sync/actions)
[![Shell](https://img.shields.io/badge/language-shell-black)](https://github.com/s4nch1tt/netmirror-sync)
[![MIT License](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

## What it does

Hits net89.cc, pulls the ad verification hash, registers the click, polls `verify2.php` until `All Done`, grabs the `t_hash_t` cookie, validates it live, and saves it to `active_cookie.txt`. Commits and pushes the updated cookie back to the repo so the app can read it on cold start.

## Files

| File | Purpose |
|------|---------|
| `sync.sh` | The sync script (bash) |
| `action.yml` | GitHub composite action wrapper |
| `active_cookie.txt` | Latest valid cookie (created on first run) |
| `.gitignore` | Keeps noise out of the repo |

## Use as a composite action

```yaml
jobs:
  sync:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          token: ${{ secrets.GITHUB_TOKEN }}
      - uses: ./
```

## Run locally

```bash
chmod +x sync.sh
./sync.sh
```

## Schedule every 6 hours

Create `.github/workflows/sync.yml`:

```yaml
name: Cookie Sync
on:
  schedule:
    - cron: '0 */6 * * *'
  workflow_dispatch:

jobs:
  sync:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          token: ${{ secrets.GITHUB_TOKEN }}
      - uses: ./
```

## Notes

- Runs on `ubuntu-latest` GitHub Actions runners
- No Firebase, no external accounts, no browser automation
- Cookie is stored in `active_cookie.txt` in the repo

---

Maintained by s4nch1tt
