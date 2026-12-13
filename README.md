# 🍪 NetMirror Cookie Sync

Auto-refreshes and rotates the NetMirror session cookie on GitHub Actions. No Firebase. No Python. Just shell.

[![GitHub Actions](https://img.shields.io/github/actions/workflow/status/s4nch1tt/netmirror-sync/sync.yml?label=sync)](https://github.com/s4nch1tt/netmirror-sync/actions)
[![Shell](https://img.shields.io/badge/language-shell-black)](https://github.com/s4nch1tt/netmirror-sync)
[![MIT License](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

## 🚀 What it does

Runs on GitHub Actions every 6 hours:

1. Hits net89.cc and pulls the ad verification hash
2. Registers the click and polls `verify2.php` until `All Done`
3. Grabs the `t_hash_t` cookie and validates it live
4. Saves it to `active_cookie.txt`
5. Commits and pushes the updated cookie back to the repo

## 📁 Files

| File | Purpose |
|------|---------|
| `sync.sh` | The sync script (bash) |
| `action.yml` | GitHub composite action wrapper |
| `active_cookie.txt` | Latest valid cookie (created on first run) |
| `.github/workflows/sync.yml` | Scheduled GitHub Actions workflow |
| `.gitignore` | Keeps noise out of the repo |

## ⚡ Use as a composite action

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

## 💻 Run locally

```bash
chmod +x sync.sh
./sync.sh
```

## ⏰ Schedule

Triggered every 6 hours via `schedule` cron, or manually from the Actions tab with `workflow_dispatch`.

## ✨ Notes

- Runs on GitHub Actions runners
- No Firebase, no external accounts, no browser automation
- Cookie stored in `active_cookie.txt` in the repo

---

Maintained by s4nch1tt 🔧
