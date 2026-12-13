#!/usr/bin/env python3
"""Adds the "ad guard" to MainActivity: a small channel (getscore/ad_guard)
that the app calls when a full screen ad hangs on a black screen (it brings
the app back on top, which closes the stuck ad screen) and when the person taps
"Keep 9etScore working" in Settings (opens the phone's Settings page of the app). Safe to run twice.

Run from the repo root after `android/` exists (the workflow does it).
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAIN = ROOT / "android" / "app" / "src" / "main"

KOTLIN = """package {pkg}

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// getscore-ad-guard
class MainActivity : FlutterActivity() {{
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "getscore/ad_guard")
            .setMethodCallHandler {{ call, result ->
                if (call.method == "closeAdScreen") {{
                    // Bring the app back on top. CLEAR_TOP finishes the ad
                    // screen that sits above it in this task.
                    try {{
                        val back = Intent(this, MainActivity::class.java)
                        back.addFlags(
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                        )
                        startActivity(back)
                        result.success(true)
                    }} catch (e: Exception) {{
                        result.success(false)
                    }}
                }} else if (call.method == "openAppSettings") {{
                    // The phone's Settings page of this app (Battery, Auto-start).
                    try {{
                        val page = Intent(
                            android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            android.net.Uri.parse("package:" + packageName)
                        )
                        page.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(page)
                        result.success(true)
                    }} catch (e: Exception) {{
                        result.success(false)
                    }}
                }} else {{
                    result.notImplemented()
                }}
            }}
    }}
}}
"""


def fail(msg: str) -> None:
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def main() -> None:
    if not MAIN.exists():
        fail("android/ not generated yet")
    found = list(MAIN.rglob("MainActivity.kt")) + list(MAIN.rglob("MainActivity.java"))
    if not found:
        fail("MainActivity not found under android/app/src/main")
    src = found[0]
    text = src.read_text()
    if "getscore-ad-guard" in text:
        print("ad guard: already in place")
        return
    m = re.search(r"^\s*package\s+([\w.]+)", text, re.M)
    if not m:
        fail("could not read the package of MainActivity")
    target = src.with_suffix(".kt")
    target.write_text(KOTLIN.format(pkg=m.group(1)))
    if src.suffix == ".java":
        src.unlink()
    print(f"ad guard: written to {target.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
