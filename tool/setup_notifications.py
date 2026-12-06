#!/usr/bin/env python3
"""Prepares the generated android/ project for kickoff reminders.

Run from the repo root AFTER `android/` exists (the GitHub workflow does it):

    python3 tool/setup_notifications.py

The notifications package needs three things:
  1. Java "desugaring" switched on in android/app/build.gradle(.kts)
  2. permissions in AndroidManifest.xml (notifications, restart after reboot)
  3. two receivers in AndroidManifest.xml (fire a scheduled reminder, and put
     reminders back after the phone restarts)
Safe to run twice.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "android" / "app"
MANIFEST = APP / "src" / "main" / "AndroidManifest.xml"
MARK = "fulltime-notifications"
DESUGAR = "com.android.tools:desugar_jdk_libs:2.1.4"

PERMISSIONS = """<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <!-- fulltime-notifications -->
    """

RECEIVERS = """
        <!-- fulltime-notifications -->
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""


def fail(msg):
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def patch_gradle():
    kts = APP / "build.gradle.kts"
    groovy = APP / "build.gradle"
    if kts.exists():
        path, is_kts = kts, True
    elif groovy.exists():
        path, is_kts = groovy, False
    else:
        fail("android/app/build.gradle(.kts) not found. Generate the android folder first.")
    text = path.read_text()
    if "coreLibraryDesugaring" in text:
        print(f"{path.name}: desugaring already set up")
        return
    flag = "isCoreLibraryDesugaringEnabled = true" if is_kts else "coreLibraryDesugaringEnabled true"
    text, n = re.subn(r"(compileOptions\s*\{)", "\\1\n        " + flag, text, count=1)
    if n == 0:
        fail("could not find compileOptions in " + path.name)
    dep = (
        f'\ndependencies {{\n    coreLibraryDesugaring("{DESUGAR}")\n}}\n'
        if is_kts
        else f"\ndependencies {{\n    coreLibraryDesugaring '{DESUGAR}'\n}}\n"
    )
    text += dep
    path.write_text(text)
    print(f"{path.name}: desugaring switched on")


def patch_manifest():
    if not MANIFEST.exists():
        fail("AndroidManifest.xml not found. Generate android/ first.")
    text = MANIFEST.read_text()
    if MARK in text:
        print("AndroidManifest.xml: reminders already set up")
        return
    if "<application" not in text or "</application>" not in text:
        fail("no <application> block in AndroidManifest.xml")
    text = text.replace("<application", PERMISSIONS + "<application", 1)
    text = text.replace("</application>", RECEIVERS + "    </application>", 1)
    MANIFEST.write_text(text)
    print("AndroidManifest.xml: reminders set up")


if __name__ == "__main__":
    patch_gradle()
    patch_manifest()
