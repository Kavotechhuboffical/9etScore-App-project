#!/usr/bin/env python3
"""Adds the Fulltime home-screen widget to the generated android/ project.

Run from the repo root AFTER `android/` exists (the GitHub workflow does it):

    python3 tool/setup_widget.py

It copies the files from tool/android_widget/ into android/app/src/main/
and registers the widget in AndroidManifest.xml. Safe to run twice.
"""
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tool" / "android_widget"
MAIN = ROOT / "android" / "app" / "src" / "main"
MANIFEST = MAIN / "AndroidManifest.xml"
MARK = "fulltime-widget"

RECEIVER = """
        <!-- fulltime-widget -->
        <receiver android:name=".FulltimeWidgetProvider" android:exported="true">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE"/>
            </intent-filter>
            <meta-data android:name="android.appwidget.provider"
                       android:resource="@xml/fulltime_widget_info"/>
        </receiver>
"""


def fail(msg):
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def main():
    if not MANIFEST.exists():
        fail("android/app/src/main/AndroidManifest.xml not found. Generate android/ first.")

    # The widget class lives next to MainActivity, in the app's own package.
    activity = None
    for ext in ("kt", "java"):
        found = list(MAIN.rglob(f"MainActivity.{ext}"))
        if found:
            activity = found[0]
            break
    if activity is None:
        fail("MainActivity not found under android/app/src/main")
    m = re.search(r"(?m)^package\s+([\w.]+)", activity.read_text())
    if not m:
        fail("could not read the package of MainActivity")
    package = m.group(1)

    kt = SRC / "FulltimeWidgetProvider.kt"
    target = activity.parent / "FulltimeWidgetProvider.kt"
    target.write_text(kt.read_text().replace("__PACKAGE__", package))
    print(f"widget class written to {target.relative_to(ROOT)} (package {package})")

    for sub in ("layout", "xml", "drawable"):
        dest = MAIN / "res" / sub
        dest.mkdir(parents=True, exist_ok=True)
        for f in (SRC / "res" / sub).iterdir():
            shutil.copy(f, dest / f.name)

    text = MANIFEST.read_text()
    if MARK in text:
        print("AndroidManifest.xml: widget already registered")
        return
    if "</application>" not in text:
        fail("no </application> in AndroidManifest.xml")
    text = text.replace("</application>", RECEIVER + "    </application>", 1)
    MANIFEST.write_text(text)
    print("AndroidManifest.xml: widget registered")


if __name__ == "__main__":
    main()
