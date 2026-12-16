#!/usr/bin/env python3
"""Create a GitHub Release with properly encoded newlines in the body."""
import sys
import json
import urllib.request
import urllib.error


def main():
    if len(sys.argv) < 7:
        print("Usage: create_release.py <cookie> <gen_time> <exp_time> <tag> <title> <token>", file=sys.stderr)
        sys.exit(1)

    cookie = sys.argv[1]
    gen = sys.argv[2]
    exp = sys.argv[3]
    tag = sys.argv[4]
    title = sys.argv[5]
    token = sys.argv[6]

    body = (
        "Auto-synced NetMirror cookie\n\n"
        "Cookie: " + cookie + "\n"
        "Generated: " + gen + "\n"
        "Expires: " + exp + "\n"
    )

    payload = json.dumps({
        "tag_name": tag,
        "name": title,
        "body": body,
    }).encode("utf-8")

    req = urllib.request.Request(
        "https://api.github.com/repos/s4nch1tt/netmirror-sync/releases",
        data=payload,
        headers={
            "Authorization": "Bearer " + token,
            "Accept": "application/vnd.github+json",
            "Content-Type": "application/json",
            "User-Agent": "python-urllib",
        },
        method="POST",
    )

    try:
        with urllib.request.urlopen(req) as resp:
            print(f"Release created: {tag}")
    except urllib.error.HTTPError as e:
        body = e.read().decode() if e.read() else ""
        print(f"ERROR: Release creation failed: {e.code} {body}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
