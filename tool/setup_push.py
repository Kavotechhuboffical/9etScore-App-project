#!/usr/bin/env python3
"""Prepares the generated android/ project for Firebase push notifications (FCM).

Run from the repo root AFTER `android/` exists and AFTER the workflow has written
android/app/google-services.json (from the GOOGLE_SERVICES_JSON secret):

    python3 tool/setup_push.py

It does four things:
  1. checks google-services.json is there and is for package com.getscore.app
  2. adds the Google services Gradle plugin (settings + app build file)
  3. adds the POST_NOTIFICATIONS permission if it is missing
  4. tells Firebase which small icon, colour and channel to use by default
     (the server picks the real channel per message; this is the fallback)
Safe to run twice.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ANDROID = ROOT / "android"
APP = ANDROID / "app"
MANIFEST = APP / "src" / "main" / "AndroidManifest.xml"
JSON_FILE = APP / "google-services.json"
PACKAGE = "com.getscore.app"
PLUGIN_ID = "com.google.gms.google-services"
PLUGIN_VERSION = "4.4.2"
MARK = "getscore-push"

ICON_XML = """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#FFFFFFFF"
        android:pathData="M12,2C6.48,2 2,6.48 2,12s4.48,10 10,10 10,-4.48 10,-10S17.52,2 12,2zM12,4.1l3.1,2.25 -1.18,3.65h-3.84L8.9,6.35 12,4.1zM5.1,9.1l2.6,-1.9 1.2,3.7 -3.1,2.25L4.1,11.2c0,-0.7 0.4,-1.5 1,-2.1zM8.2,18.2l-1.4,-2.4 3.1,-2.25h4.2l3.1,2.25 -1.4,2.4C14.6,19 13.4,19.4 12,19.4s-2.6,-0.4 -3.8,-1.2zM18.9,13.2l-3.1,-2.25 1.2,-3.7 2.6,1.9c0.6,0.6 1,1.4 1,2.1l-1.7,2z"/>
</vector>
"""

META = """<!-- getscore-push -->
        <meta-data
            android:name="com.google.firebase.messaging.default_notification_icon"
            android:resource="@drawable/ic_stat_notify"/>
        <meta-data
            android:name="com.google.firebase.messaging.default_notification_color"
            android:resource="@color/getscore_notify_color"/>
        <meta-data
            android:name="com.google.firebase.messaging.default_notification_channel_id"
            android:value="match_events"/>
    """


def fail(msg):
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def check_json():
    if not JSON_FILE.exists():
        fail("android/app/google-services.json is missing. Add the GOOGLE_SERVICES_JSON secret.")
    try:
        data = json.loads(JSON_FILE.read_text())
    except Exception:
        fail("google-services.json is not valid JSON. Paste the whole file into the secret.")
    names = [
        c.get("client_info", {}).get("android_client_info", {}).get("package_name")
        for c in data.get("client", [])
    ]
    if PACKAGE not in names:
        fail(f"google-services.json is for {names}, but the app is {PACKAGE}.")
    print("google-services.json: found, package matches")


def pick(*names):
    for n in names:
        p = n
        if p.exists():
            return p
    return None


def patch_settings():
    path = pick(ANDROID / "settings.gradle.kts", ANDROID / "settings.gradle")
    if path is None:
        fail("android/settings.gradle(.kts) not found.")
    text = path.read_text()
    if PLUGIN_ID in text:
        print(f"{path.name}: plugin already declared")
        return
    kts = path.suffix == ".kts"
    line = (
        f'    id("{PLUGIN_ID}") version "{PLUGIN_VERSION}" apply false\n'
        if kts
        else f'    id "{PLUGIN_ID}" version "{PLUGIN_VERSION}" apply false\n'
    )
    m = re.search(r"plugins\s*\{", text)
    if not m:
        fail("no plugins { } block in " + path.name)
    # the LAST plugins block is the one that lists the Android plugins
    # (an earlier one may sit inside pluginManagement). Find a block that
    # already mentions com.android.application.
    idx = None
    for mm in re.finditer(r"plugins\s*\{", text):
        end = text.find("}", mm.end())
        if "com.android.application" in text[mm.end():end]:
            idx = mm
    if idx is None:
        fail("no plugins block with com.android.application in " + path.name)
    pos = idx.end()
    text = text[:pos] + "\n" + line.rstrip("\n") + text[pos:]
    path.write_text(text)
    print(f"{path.name}: plugin declared")


def patch_app_build():
    path = pick(APP / "build.gradle.kts", APP / "build.gradle")
    if path is None:
        fail("android/app/build.gradle(.kts) not found.")
    text = path.read_text()
    if PLUGIN_ID in text:
        print(f"{path.name}: plugin already applied")
        return
    kts = path.suffix == ".kts"
    line = f'    id("{PLUGIN_ID}")' if kts else f'    id "{PLUGIN_ID}"'
    m = re.search(r"plugins\s*\{", text)
    if not m:
        fail("no plugins { } block in " + path.name)
    end = text.find("}", m.end())  # put it last, after the Android plugin
    text = text[:end].rstrip() + "\n" + line + "\n" + text[end:]
    path.write_text(text)
    print(f"{path.name}: plugin applied")


def patch_manifest():
    if not MANIFEST.exists():
        fail("AndroidManifest.xml not found.")
    text = MANIFEST.read_text()
    if MARK in text:
        print("AndroidManifest.xml: push already set up")
        return
    if "android.permission.POST_NOTIFICATIONS" not in text:
        text = text.replace(
            "<application",
            '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application',
            1,
        )
    if "<application" not in text or "</application>" not in text:
        fail("no <application> block in AndroidManifest.xml")
    text = text.replace("</application>", "    " + META + "</application>", 1)
    MANIFEST.write_text(text)
    print("AndroidManifest.xml: push set up")


def write_resources():
    res = APP / "src" / "main" / "res"
    (res / "drawable").mkdir(parents=True, exist_ok=True)
    (res / "drawable" / "ic_stat_notify.xml").write_text(ICON_XML)
    values = res / "values"
    values.mkdir(parents=True, exist_ok=True)
    colors = values / "getscore_push_colors.xml"
    colors.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        '    <color name="getscore_notify_color">#1BB3A6</color>\n</resources>\n'
    )
    print("res: small icon and colour written")


if __name__ == "__main__":
    check_json()
    patch_settings()
    patch_app_build()
    patch_manifest()
    write_resources()
