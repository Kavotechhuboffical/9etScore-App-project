#!/usr/bin/env python3
"""Adds the 9etScore home-screen widget to the generated android/ project.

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
MARK = "getscore-widget"

RECEIVER = """
        <!-- getscore-widget -->
        <receiver android:name=".GetScoreWidgetProvider" android:exported="true">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE"/>
            </intent-filter>
            <meta-data android:name="android.appwidget.provider"
                       android:resource="@xml/getscore_widget_info"/>
        </receiver>
"""


def fail(msg):
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


# Redraws the widget when the person leaves the app.
ON_STOP = """    // getscore-widget-refresh
    override fun onStop() {
        super.onStop()
        val manager = android.appwidget.AppWidgetManager.getInstance(this)
        val ids = manager.getAppWidgetIds(
            android.content.ComponentName(this, GetScoreWidgetProvider::class.java)
        )
        if (ids.isNotEmpty()) GetScoreWidgetProvider().onUpdate(this, manager, ids)
    }
"""


def refresh_on_leave(activity):
    """Adds onStop() to MainActivity (with or without the ad guard in it)."""
    text = activity.read_text()
    if "getscore-widget-refresh" in text:
        return
    head = re.search(r"class MainActivity\s*:\s*FlutterActivity\(\)[ \t]*(\{)?", text)
    if not head:
        fail("could not find the MainActivity class")
    if head.group(1):
        text = text[:head.end()] + "\n" + ON_STOP + text[head.end():]
    else:
        text = text[:head.end()].rstrip() + " {\n" + ON_STOP + "}\n" + text[head.end():]
    activity.write_text(text)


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

    kt = SRC / "GetScoreWidgetProvider.kt"
    target = activity.parent / "GetScoreWidgetProvider.kt"
    target.write_text(kt.read_text().replace("__PACKAGE__", package))
    print(f"widget class written to {target.relative_to(ROOT)} (package {package})")

    for sub in ("layout", "xml", "drawable"):
        dest = MAIN / "res" / sub
        dest.mkdir(parents=True, exist_ok=True)
        for f in (SRC / "res" / sub).iterdir():
            shutil.copy(f, dest / f.name)

    refresh_on_leave(activity)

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
