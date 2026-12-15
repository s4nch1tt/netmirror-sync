#!/usr/bin/env python3
"""Update README.md Releases section with latest GitHub release data."""
import subprocess, json, re, os, sys
from datetime import datetime, timezone, timedelta

# Accept tag and download URL as command-line arguments
tag = sys.argv[1] if len(sys.argv) > 1 else 'N/A'
download = sys.argv[2] if len(sys.argv) > 2 else '#'

# Read cookie info from active_cookie.txt
cookie_val = 'N/A'
gen_val = 'N/A'
exp_val = 'N/A'
if os.path.exists('active_cookie.txt'):
    with open('active_cookie.txt', 'r') as f:
        for line in f:
            line = line.strip()
            if line.startswith('cookie='):
                cookie_val = line[len('cookie='):]
                # Strip t_hash_t= prefix if present
                if cookie_val.startswith('t_hash_t='):
                    cookie_val = cookie_val[len('t_hash_t='):]
            elif line.startswith('cookie_gen_time='):
                gen_val = line[len('cookie_gen_time='):]
            elif line.startswith('cookie_expiry_time='):
                exp_val = line[len('cookie_expiry_time='):]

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
