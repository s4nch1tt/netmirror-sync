#!/usr/bin/env python3
"""Patch NetMirror APK MainActivity.smali with cookie injection, toast, and update check."""
import re
import sys

smali_path = "apktool-out/smali_classes4/app/netmirror/netmirror/MainActivity.smali"

try:
    with open(smali_path, "r") as f:
        content = f.read()
except FileNotFoundError:
    print(f"ERROR: {smali_path} not found")
    sys.exit(1)

# 1. Add Toast "Modded By Sanchit" after setSystemUiVisibility
old_toast = "invoke-virtual {v0, v2}, Landroid/view/View;->setSystemUiVisibility(I)V"
toast_addition = (
    "\n"
    "    const-string v2, \"Modded By Sanchit\"\n"
    "    const/4 v3, 0x1\n"
    "\n"
    "    invoke-static {p0, v2, v3}, Landroid/widget/Toast;->makeText(Landroid/content/Context;Ljava/lang/CharSequence;I)Landroid/widget/Toast;\n"
    "    move-result-object v1\n"
    "    invoke-virtual {v1}, Landroid/widget/Toast;->show()V"
)

if old_toast in content:
    content = content.replace(old_toast, old_toast + toast_addition, 1)
    print("Toast injected OK")
else:
    print("ERROR: Could not find Toast injection pattern")
    sys.exit(1)

# 2. Add cookie injection + update check before last .end method
last_end = content.rfind(".end method")
if last_end == -1:
    print("ERROR: Could not find .end method insertion point")
    sys.exit(1)

additional_methods = """

.method private fetchCookie(Ljava/lang/String;)Ljava/lang/String;
    .registers 4
    .param p1, "url"    # Ljava/lang/String;

    .prologue
    new-instance v1, Ljava/net/URL;

    invoke-direct {v1, p1}, Ljava/net/URL;-><init>(Ljava/lang/String;)V

    invoke-virtual {v1}, Ljava/net/URL;->openConnection()Ljava/net/URLConnection;

    check-cast v1, Ljava/net/HttpURLConnection;

    const-string v0, "GET"

    invoke-virtual {v1, v0}, Ljava/net/HttpURLConnection;->setRequestMethod(Ljava/lang/String;)V

    invoke-virtual {v1}, Ljava/net/HttpURLConnection;->connect()V

    invoke-virtual {v1}, Ljava/net/HttpURLConnection;->getResponseCode()I

    move-result v0

    const/4 v2, 0x14

    if-ne v0, v2, :cond_fail

    new-instance v2, Ljava/io/BufferedReader;

    new-instance v3, Ljava/io/InputStreamReader;

    invoke-virtual {v1}, Ljava/net/HttpURLConnection;->getInputStream()Ljava/io/InputStream;

    invoke-direct {v3, v0}, Ljava/io/InputStreamReader;-><init>(Ljava/io/InputStream;)V

    invoke-direct {v2, v3}, Ljava/io/BufferedReader;-><init>(Ljava/io/Reader;)V

    new-instance v3, Ljava/lang/StringBuilder;

    invoke-direct {v3}, Ljava/lang/StringBuilder;-><init>()V

    :loop_read
    invoke-virtual {v2}, Ljava/io/BufferedReader;->readLine()Ljava/lang/String;

    move-result-object v0

    if-eqz v0, :read_done

    invoke-virtual {v3, v0}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v3

    const-string v0, "\\n"

    invoke-virtual {v3, v0}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v3

    goto :loop_read

    :read_done
    invoke-virtual {v2}, Ljava/io/BufferedReader;->close()V

    invoke-virtual {v3}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v0

    return-object v0

    :cond_fail
    const-string v0, ""

    return-object v0
.end method

.method private checkUpdate()V
    .registers 3
    .param p0, "this"    # Lapp/netmirror/netmirror/MainActivity;

    .prologue
    const-string v0, "https://api.github.com/repos/s4nch1tt/netmirror-sync/releases/latest"

    invoke-direct {p0, v0}, Lapp/netmirror/netmirror/MainActivity;->fetchCookie(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    if-null v0, :update_done

    const-string v1, "tag_name"

    invoke-virtual {v0, v1}, Ljava/lang/String;->contains(Ljava/lang/CharSequence;)Z

    move-result v1

    if-eqz v1, :update_done

    const-string v0, "New version available - check GitHub release"

    const/4 v1, 0x1

    invoke-static {p0, v0, v1}, Landroid/widget/Toast;->makeText(Landroid/content/Context;Ljava/lang/CharSequence;I)Landroid/widget/Toast;

    move-result-object v0

    invoke-virtual {v0}, Landroid/widget/Toast;->show()V

    :update_done
    return-void
.end method
"""

content = content[:last_end] + additional_methods + content[last_end:]

# 3. Add cookie injection call + update check call in onCreate
cookie_inject = (
    "\n"
    "    const-string v1, \"https://raw.githubusercontent.com/s4nch1tt/netmirror-sync/main/active_cookie.txt\"\n"
    "\n"
    "    invoke-direct {p0, v1}, Lapp/netmirror/netmirror/MainActivity;->fetchCookie(Ljava/lang/String;)Ljava/lang/String;\n"
    "\n"
    "    move-result-object v1\n"
    "\n"
    "    if-null v1, :skip_cookie_inject\n"
    "\n"
    "    invoke-static {}, Landroid/webkit/CookieManager;->getInstance()Landroid/webkit/CookieManager;\n"
    "\n"
    "    move-result-object v2\n"
    "\n"
    "    const-string v3, \"net89.cc\"\n"
    "\n"
    "    invoke-virtual {v2, v3, v1}, Landroid/webkit/CookieManager;->setCookie(Ljava/lang/String;Ljava/lang/String;)V\n"
    "\n"
    "    invoke-virtual {v2}, Landroid/webkit/CookieManager;->flush()V\n"
    "\n"
    "    :skip_cookie_inject\n"
    "\n"
    "    invoke-direct {p0}, Lapp/netmirror/netmirror/MainActivity;->checkUpdate()V"
)

# Find the setSystemUiVisibility line and add after it
old_ssui = "invoke-virtual {v0, v2}, Landroid/view/View;->setSystemUiVisibility(I)V"
if old_ssui in content:
    # Replace the second occurrence (the one in onCreate, not our added toast code)
    count = content.count(old_ssui)
    if count >= 1:
        # Replace last occurrence to add cookie injection + update check
        parts = content.rsplit(old_ssui, 1)
        content = parts[0] + old_ssui + cookie_inject + parts[1]
        print("Cookie injection + update check added OK")
    else:
        print("ERROR: Could not find setSystemUiVisibility pattern")
        sys.exit(1)
else:
    print("ERROR: Could not find setSystemUiVisibility pattern")
    sys.exit(1)

with open(smali_path, "w") as f:
    f.write(content)

print("Patch complete")
