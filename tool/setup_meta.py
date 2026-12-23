#!/usr/bin/env python3
"""Adds the Meta (Facebook) app ID and client token to the Android project.

Run from the repo root after `flutter create`. Both values are meant to be
inside the app. The App Secret must never be put here.
"""
from pathlib import Path

APP_ID = "1746873313622417"
CLIENT_TOKEN = "0fc5aaa9231ac4431bf7dc748e74f127"

main = Path("android/app/src/main")
values = main / "res" / "values"
values.mkdir(parents=True, exist_ok=True)
(values / "facebook.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
    f'    <string name="facebook_app_id">{APP_ID}</string>\n'
    f'    <string name="facebook_client_token">{CLIENT_TOKEN}</string>\n'
    "</resources>\n"
)

manifest = main / "AndroidManifest.xml"
text = manifest.read_text()
if "com.facebook.sdk.ApplicationId" not in text:
    meta = "".join(
        f'        <meta-data android:name="com.facebook.sdk.{name}" android:value="{value}"/>\n'
        for name, value in (
            ("ApplicationId", "@string/facebook_app_id"),
            ("ClientToken", "@string/facebook_client_token"),
            # Stays off until lib/meta.dart has checked the consent rule.
            ("AutoLogAppEventsEnabled", "false"),
        )
    )
    if "</application>" not in text:
        raise SystemExit("setup_meta: no </application> in the manifest")
    manifest.write_text(text.replace("</application>", meta + "    </application>", 1))
print("setup_meta: Meta app ID and client token added")
