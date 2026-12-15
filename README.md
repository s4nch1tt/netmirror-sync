# 🍪 NetMirror Cookie Sync

<p align="center">
  <img src="https://img.shields.io/badge/NetMirror-Cookie%20Sync-ff6b6b?style=for-the-badge&logo=github-actions" alt="NetMirror Cookie Sync" />
  <img src="https://img.shields.io/badge/Schedule-cron--job.org-4ecdc4?style=for-the-badge&logo=clock" alt="Schedule" />
  <img src="https://img.shields.io/badge/Status-Active-45b7d1?style=for-the-badge" alt="Status" />
</p>

<p align="center">
  Auto-refreshes and rotates the NetMirror session cookie via GitHub Actions every 30 minutes.
</p>

---

## 📋 Table of Contents

- [🚀 Features](#-features)
- [⚙️ How It Works](#️-how-it-works)
- [📁 Files](#-files)
- [🛠️ Setup](#-setup)
- [▶️ Run Locally](#-run-locally)
- [🍪 Cookie Refresh Logic](#-cookie-refresh-logic)
- [🔧 Troubleshooting](#-troubleshooting)
- [📊 Current Cookie Status](#-current-cookie-status)

---

## 🚀 Features

| Feature | Description |
|---------|-------------|
| 🔄 **Auto Refresh** | Cookie refreshes every 30 minutes via cron-job.org |
| 🎭 **Stealth Browser** | Playwright + stealth mode bypasses Cloudflare bot detection |
| ✅ **Live Validation** | Cookie validated against net89.cc before saving |
| 🚀 **GitHub Release** | Auto-creates release with `active_cookie.txt` as downloadable asset |
| ⏰ **Smart Timing** | Only refreshes when ≤30 minutes remain before expiry |
| 🔒 **Secure** | Uses GitHub PAT with `workflow` scope for API triggers |

---

## ⚙️ How It Works

```text
┌─────────────┐      ┌──────────────────┐      ┌─────────────────┐
│ cron-job.org │ ───▶ │ GitHub Actions   │ ───▶ │ sync.sh         │
│ (every 30m)  │      │ workflow_dispatch│      │ (Playwright)    │
└─────────────┘      └──────────────────┘      └────────┬────────┘
                                                        │
                                                        ▼
                                              ┌─────────────────┐
                                              │ net89.cc        │
                                              │ (fetch cookie)  │
                                              └────────┬────────┘
                                                       │
                                                       ▼
                                              ┌─────────────────┐
                                              │ GitHub Release  │
                                              │ + active_cookie │
                                              │ .txt asset      │
                                              └─────────────────┘
```

### Step-by-Step Flow

1. **cron-job.org** sends `POST` to GitHub Actions `workflow_dispatch` API every 30 minutes
2. **GitHub Actions** starts `sync.yml` on `main` branch
3. **`sync.sh`** checks if existing cookie has ≤30 minutes remaining
4. If expired: fetches ad verification hash via Playwright stealth browser
5. Registers click and polls `verify2.php` until `All Done`
6. Extracts `t_hash_t` cookie and validates it live against net89.cc
7. Saves to `active_cookie.txt`, commits, pushes to `main`
8. Creates GitHub Release with `active_cookie.txt` as downloadable asset

---

## 📁 Files

| File | Purpose |
|------|---------|
| `sync.sh` | Main sync script (bash + Playwright stealth) |
| `active_cookie.txt` | Latest valid cookie with expiry timestamp |
| `.github/workflows/sync.yml` | Main workflow (triggered by cron-job.org) |
| `.github/workflows/test-sync.yml` | Test workflow for manual verification |
| `README.md` | This file |

---

## 🛠️ Setup

### Prerequisites

- GitHub repository with Actions enabled
- Personal Access Token with `workflow` scope
- cron-job.org account (free tier)

### External Cron Configuration

Create a cron job at [cron-job.org](https://cron-job.org):

| Field | Value |
|-------|-------|
| **URL** | `https://api.github.com/repos/s4nch1tt/netmirror-sync/actions/workflows/sync.yml/dispatches` |
| **Method** | `POST` |
| **Schedule** | `*/30 * * * *` (every 30 minutes) |
| **Header: Authorization** | `token ghp_YOUR_PAT_HERE` |
| **Header: Accept** | `application/vnd.github+json` |
| **Header: User-Agent** | `cron-job.org` |
| **Body** | `{"ref":"main"}` |

### Import from cURL

```bash
curl -X POST "https://api.github.com/repos/s4nch1tt/netmirror-sync/actions/workflows/sync.yml/dispatches" \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: token ghp_YOUR_PAT_HERE" \
  -H "User-Agent: cron-job.org" \
  -d '{"ref":"main"}'
```

---

## ▶️ Run Locally

```bash
# Clone the repository
git clone https://github.com/s4nch1tt/netmirror-sync.git
cd netmirror-sync

# Make script executable
chmod +x sync.sh

# Run the sync
./sync.sh
```

### Required Dependencies (local)

```bash
sudo apt-get install -y libnss3 libatk1.0-0 libcups2 libdrm2 libxkbcommon0 \
  libxcomposite1 libxdamage1 libxrandr2 libgbm1 libpango-1.0-0 \
  libpangocairo-1.0-0 libgtk-3-0

pip install playwright playwright-stealth
playwright install --with-deps chromium
```

---

## 🍪 Cookie Refresh Logic

| Parameter | Value |
|-----------|-------|
| Cookie lifetime | 4 hours |
| Refresh threshold | ≤30 minutes remaining |
| Max retry attempts | 3 |
| Retry delay | 10 seconds |

### When sync runs:
- ✅ Cookie has ≤30 minutes remaining → fetches new cookie
- ✅ Cookie is valid (>30 minutes remaining) → skips sync

### Cookie file format (`active_cookie.txt`):
```
cookie=t_hash_t=xxxx::xxxx::xxxx::ni::m
cookie_gen_time=2026-12-15T12:51:01Z
cookie_expiry_time=2026-12-15T16:51:01Z
```

---

<!-- RELEASES_START -->
## 🚀 Latest Releases

> 📦 Auto-updated when a new cookie is synced

| Release | Tag | Cookie | Generated (IST) | Expires (IST) | Download |
|---------|-----|--------|-----------------|---------------|----------|
| Latest | cookie-20261215-185515 | `df632fbe1789fc1ebf3a9bae8403e2c4::c369c213e5adc52a05ce34028d6991c5::1797352581::su::m` | 2026-12-15 22:06:22 IST | 2026-12-16 02:06:22 IST | [Download](https://github.com/s4nch1tt/netmirror-sync/releases/download/cookie-20261215-185515/active_cookie.txt) |

[View All Releases](https://github.com/s4nch1tt/netmirror-sync/releases)

---
<!-- RELEASES_END -->

---

## 🔧 Troubleshooting

| Issue | Solution |
|-------|----------|
| `ERROR: no addhash found` | net89.cc may be blocking runner IP — Playwright stealth mode enabled |
| Cookie not refreshing | Check cron-job.org is sending POST to workflow_dispatch API |
| GitHub Release not created | Verify `GH_TOKEN` secret is set in repository settings |
| Workflow fails | Check Actions tab logs; ensure `sync.yml` is on `main` branch |

### Manual Trigger

Go to [Actions tab](https://github.com/s4nch1tt/netmirror-sync/actions) → **Cookie Sync** → **Run workflow**

---

## 📜 License

MIT License

---

<p align="center">
  Made with ❤️ for NetMirror users
</p>
