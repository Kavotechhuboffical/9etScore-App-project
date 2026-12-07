#!/usr/bin/env python3
"""Switches the generated Android project to release signing.

Run from the repo root AFTER the `android/` folder has been generated
(the GitHub workflow does this for you):

    python3 tool/setup_android.py

It reads the key from android/key.properties, which the workflow writes from
your GitHub secrets. It is safe to run twice.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "android" / "app"
MARK = "getscore-setup"
KEYSTORE_FILE = "getscore-release.jks"


def fail(msg: str) -> None:
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def signing_block(is_kts: bool) -> str:
    if is_kts:
        return f"""
    signingConfigs {{
        create("release") {{
            val kp = Properties()
            val kf = rootProject.file("key.properties")
            if (kf.exists()) kf.inputStream().use {{ kp.load(it) }}
            storeFile = file(kp.getProperty("storeFile") ?: "{KEYSTORE_FILE}")
            storePassword = kp.getProperty("storePassword")
            keyAlias = kp.getProperty("keyAlias")
            keyPassword = kp.getProperty("keyPassword")
        }}
    }}"""
    return f"""
    signingConfigs {{
        release {{
            def kp = new Properties()
            def kf = rootProject.file("key.properties")
            if (kf.exists()) kf.withInputStream {{ kp.load(it) }}
            storeFile file(kp['storeFile'] ?: '{KEYSTORE_FILE}')
            storePassword kp['storePassword']
            keyAlias kp['keyAlias']
            keyPassword kp['keyPassword']
        }}
    }}"""


def main() -> None:
    kts = APP / "build.gradle.kts"
    groovy = APP / "build.gradle"
    if kts.exists():
        path, is_kts = kts, True
    elif groovy.exists():
        path, is_kts = groovy, False
    else:
        fail("android/app/build.gradle(.kts) not found. Generate the android folder first.")

    text = path.read_text()
    if MARK in text:
        print(f"{path.name}: already set up")
        return

    # `java.util.Properties` would resolve to Gradle's `java` extension inside
    # android { }, so import the class at the top of the file instead.
    if is_kts and "import java.util.Properties" not in text:
        text = "import java.util.Properties\n\n" + text

    text, n1 = re.subn(
        r"(?m)^(android\s*\{)",
        "\\1\n    // " + MARK + signing_block(is_kts),
        text,
        count=1,
    )
    if n1 == 0:
        fail("could not find the `android {` block in " + path.name)

    if is_kts:
        text, n2 = re.subn(
            r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
            'signingConfig = signingConfigs.getByName("release")',
            text,
            count=1,
        )
    else:
        text, n2 = re.subn(
            r"signingConfig\s+signingConfigs\.debug",
            "signingConfig signingConfigs.release",
            text,
            count=1,
        )
    if n2 == 0:
        fail("could not switch the release build to the release signing key")

    path.write_text(text)
    print(f"{path.name}: release signing set up")


if __name__ == "__main__":
    main()
