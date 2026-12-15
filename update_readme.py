#!/usr/bin/env python3
"""Update README.md Releases section with latest GitHub release data."""
import subprocess, json, re, os
from datetime import datetime, timezone, timedelta

def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    return r.stdout.strip()

# Get latest release tag and download URL from API
tag = run(['gh', 'api', 'repos/s4nch1tt/netmirror-sync/releases/latest', '--jq', '.tag_name', '-r']) or 'N/A'
download = run(['gh', 'api', 'repos/s4nch1tt/netmirror-sync/releases/latest', '--jq', '.assets[0].browser_download_url', '-r']) or '#'

# Read cookie info from active_cookie.txt
cookie_val = 'N/A'
gen_val = 'N/A'
exp_val = 'N/A'
if os.path.exists('active_cookie.txt'):
    with open('active_cookie.txt', 'r') as f:
        for line in f:
            line = line.strip()
            if line.startswith('cookie='):
                cookie_val = line.split('=', 1)[1]
            elif line.startswith('cookie_gen_time='):
                gen_val = line.split('=', 1)[1]
            elif line.startswith('cookie_expiry_time='):
                exp_val = line.split('=', 1)[1]

# Convert times to IST
ist = timezone(timedelta(hours=5, minutes=30))
gen_ist = 'N/A'
exp_ist = 'N/A'
if gen_val != 'N/A':
    try:
        dt = datetime.strptime(gen_val, '%Y-%m-%dT%H:%M:%SZ').replace(tzinfo=timezone.utc)
        gen_ist = dt.astimezone(ist).strftime('%Y-%m-%d %H:%M:%S IST')
    except Exception:
        pass
if exp_val != 'N/A':
    try:
        dt = datetime.strptime(exp_val, '%Y-%m-%dT%H:%M:%SZ').replace(tzinfo=timezone.utc)
        exp_ist = dt.astimezone(ist).strftime('%Y-%m-%d %H:%M:%S IST')
    except Exception:
        pass

# Build section
section = f'''## 🚀 Latest Releases

> 📦 Auto-updated when a new cookie is synced

| Release | Tag | Cookie | Generated (IST) | Expires (IST) | Download |
|---------|-----|--------|-----------------|---------------|----------|
| Latest | {tag} | `{cookie_val}` | {gen_ist} | {exp_ist} | [Download]({download}) |

[View All Releases](https://github.com/s4nch1tt/netmirror-sync/releases)

---
'''

# Read and replace README
with open('README.md', 'r') as f:
    content = f.read()

pattern = r'<!-- RELEASES_START -->.*?<!-- RELEASES_END -->'
replacement = f'<!-- RELEASES_START -->\n{section.strip()}\n<!-- RELEASES_END -->'
new_content = re.sub(pattern, replacement, content, flags=re.DOTALL)

with open('README.md', 'w') as f:
    f.write(new_content)

print(f"README updated: tag={tag}, cookie={cookie_val[:20]}..., gen={gen_ist}, exp={exp_ist}")
