#!/usr/bin/env python3
"""Adds the AdMob app ID to the generated Android manifest and makes sure
minSdk is 24 or higher (the ads SDK needs it). Safe to run twice.

Run from the repo root after `android/` exists (the workflow does it).
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "android" / "app"
MANIFEST = APP / "src" / "main" / "AndroidManifest.xml"
APP_ID = "ca-app-pub-1639107082881113~6757948526"


def main() -> None:
    if not MANIFEST.exists():
        print("ERROR: android/ not generated yet", file=sys.stderr)
        sys.exit(1)

    text = MANIFEST.read_text()
    if "com.google.android.gms.ads.APPLICATION_ID" not in text:
        ads = (
            '\n        <meta-data android:name="com.google.android.gms.ads.APPLICATION_ID"'
            f' android:value="{APP_ID}" />'
        )
        text, n = re.subn(r"(<application[^>]*>)", "\\1" + ads, text, count=1)
        if n == 0:
            print("ERROR: no <application> in AndroidManifest.xml", file=sys.stderr)
            sys.exit(1)
        MANIFEST.write_text(text)

    # Network permissions, same as the Grabit app (which shows ads fine).
    text = MANIFEST.read_text()
    for perm in ("INTERNET", "ACCESS_NETWORK_STATE"):
        if f"android.permission.{perm}" not in text:
            text = re.sub(
                r"(<manifest[^>]*>)",
                "\\1\n    <uses-permission android:name=\"android.permission."
                + perm + "\"/>",
                text, count=1)
    MANIFEST.write_text(text)

    for name in ("build.gradle.kts", "build.gradle"):
        g = APP / name
        if not g.exists():
            continue
        is_kts = name.endswith(".kts")
        t = g.read_text()
        t2 = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 24", t)
        t2 = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 24", t2)
        if "getscore-ads" not in t2:
            # Same as Grabit: unpack native libraries, never shrink the code.
            t2, n = re.subn(
                r"(?m)^(android\s*\{)",
                "\\1\n    packaging { jniLibs.useLegacyPackaging = true }  // getscore-ads",
                t2, count=1)
            if is_kts:
                t2 = re.sub(
                    r"(buildTypes\s*\{\s*release\s*\{)",
                    "\\1\n            isMinifyEnabled = false\n            isShrinkResources = false",
                    t2, count=1)
            else:
                t2 = re.sub(
                    r"(buildTypes\s*\{\s*release\s*\{)",
                    "\\1\n            minifyEnabled false\n            shrinkResources false",
                    t2, count=1)
        if t2 != t:
            g.write_text(t2)
    print("ads: AdMob app ID added, minSdk checked")


if __name__ == "__main__":
    main()
