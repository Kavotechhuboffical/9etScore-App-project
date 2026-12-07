#!/usr/bin/env python3
"""Native polish for the generated android/ folder (safe to run twice):

- splash/launch background in the app's own colour (no white flash), light and
  dark, including the Android 12+ system splash;
- predictive back gesture opt-in (android:enableOnBackInvokedCallback).

Run from the repo root after `android/` exists (the workflow does it).
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAIN = ROOT / "android" / "app" / "src" / "main"
RES = MAIN / "res"
LIGHT, DARK = "#F7F6FF", "#071427"


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def colors(hexv: str) -> str:
    return f'<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="splash_bg">{hexv}</color>\n</resources>\n'


def v31(parent: str) -> str:
    return f"""<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="{parent}">
        <item name="android:windowBackground">@drawable/launch_background</item>
        <item name="android:windowSplashScreenBackground">@color/splash_bg</item>
        <item name="android:windowLayoutInDisplayCutoutMode">shortEdges</item>
        <item name="android:forceDarkAllowed">false</item>
        <item name="android:enforceNavigationBarContrast">false</item>
    </style>
</resources>
"""


LAUNCH = """<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/splash_bg" />
</layer-list>
"""


def main() -> None:
    manifest = MAIN / "AndroidManifest.xml"
    if not manifest.exists():
        print("ERROR: android/ not generated yet", file=sys.stderr)
        sys.exit(1)

    write(RES / "values" / "splash_colors.xml", colors(LIGHT))
    write(RES / "values-night" / "splash_colors.xml", colors(DARK))
    for d in ("drawable", "drawable-v21"):
        write(RES / d / "launch_background.xml", LAUNCH)
    write(RES / "values-v31" / "launch_theme.xml",
          v31("@android:style/Theme.DeviceDefault.Light.NoActionBar"))
    write(RES / "values-night-v31" / "launch_theme.xml",
          v31("@android:style/Theme.DeviceDefault.NoActionBar"))

    text = manifest.read_text()
    if "enableOnBackInvokedCallback" not in text:
        text = text.replace(
            "<application",
            '<application android:enableOnBackInvokedCallback="true"', 1)
        manifest.write_text(text)
    print("polish: splash colour + predictive back set up")


if __name__ == "__main__":
    main()
