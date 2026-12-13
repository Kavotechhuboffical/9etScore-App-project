#!/usr/bin/env python3
"""Adds the 9etScore quick settings tile (the button in the pull-down panel) to the generated android/ project.

Run from the repo root AFTER `android/` exists (the GitHub workflow does it):

    python3 tool/setup_tile.py

Copies the tile class into the app and registers the tile
service in AndroidManifest.xml. Safe to run twice. The person adds the tile
once from the edit (pencil) button of the quick settings panel.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tool" / "android_tile"
MAIN = ROOT / "android" / "app" / "src" / "main"
MANIFEST = MAIN / "AndroidManifest.xml"
MARK = "getscore-tile"

SERVICE = """
        <!-- getscore-tile -->
        <service android:name=".GetScoreTileService"
                 android:exported="true"
                 android:icon="@drawable/ic_stat_notify"
                 android:label="9etScore"
                 android:permission="android.permission.BIND_QUICK_SETTINGS_TILE">
            <intent-filter>
                <action android:name="android.service.quicksettings.action.QS_TILE"/>
            </intent-filter>
        </service>
"""


def fail(msg):
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def main():
    if not MANIFEST.exists():
        fail("android/app/src/main/AndroidManifest.xml not found. Generate android/ first.")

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

    kt = (SRC / "GetScoreTileService.kt").read_text().replace("__PACKAGE__", package)
    (activity.parent / "GetScoreTileService.kt").write_text(kt)
    print(f"tile class written next to MainActivity (package {package})")

    # The tile uses the app's own white whistle icon (the same one as the notifications),
    # which tool/setup_push.py puts in res/drawable-*dpi. So setup_push must run first.
    if not list((MAIN / "res").glob("drawable*/ic_stat_notify.png")):
        fail("ic_stat_notify.png not found. Run tool/setup_push.py before tool/setup_tile.py.")

    text = MANIFEST.read_text()
    if MARK in text:
        print("AndroidManifest.xml: tile already registered")
        return
    if "</application>" not in text:
        fail("no </application> in AndroidManifest.xml")
    MANIFEST.write_text(text.replace("</application>", SERVICE + "    </application>", 1))
    print("AndroidManifest.xml: tile registered")


if __name__ == "__main__":
    main()
