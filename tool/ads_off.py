#!/usr/bin/env python3
"""Builds the app WITHOUT any ads library (for finding a launch crash).

Run from the repo root before `flutter pub get`. It removes google_mobile_ads
from pubspec.yaml and swaps the two files that import it for empty versions.
Only used when the workflow's "ads_off" box is ticked.
"""
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STUB = ROOT / "tool" / "ads_stub"

pub = ROOT / "pubspec.yaml"
text = pub.read_text()
text, n = re.subn(r"(?m)^[ \t]*google_mobile_ads:.*\n", "", text)
pub.write_text(text)

shutil.copy(STUB / "ad_service.dart", ROOT / "lib" / "ads" / "ad_service.dart")
shutil.copy(STUB / "ad_banner.dart", ROOT / "lib" / "widgets" / "ad_banner.dart")
print(f"ads_off: removed {n} pubspec line(s), ad files replaced with empty ones")
