#!/usr/bin/env python3
"""Prepare the generated Flutter Android wrapper for the Arcode app.

`flutter create` regenerates the platform folder on every CI run, so the pieces
the app actually needs (cleartext LAN access, launcher label, dark splash,
Arcode icon, SDK floor) are re-applied here instead of being hand-edited in a
generated file.
"""

from __future__ import annotations

import argparse
import re
import shutil
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ANDROID_NS = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ANDROID_NS)

APP_LABEL = "Arcode"
REQUIRED_PERMISSIONS = (
    "android.permission.INTERNET",
    "android.permission.ACCESS_NETWORK_STATE",
)
ICON_DENSITIES = ("mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi")

MANIFEST = f"""<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="{ANDROID_NS}">
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
    <queries>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
        <intent>
            <action android:name="android.intent.action.PROCESS_TEXT" />
            <data android:mimeType="text/plain" />
        </intent>
    </queries>
    <application
        android:name="${{applicationName}}"
        android:label="{APP_LABEL}"
        android:icon="@mipmap/ic_launcher"
        android:usesCleartextTraffic="true">
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:launchMode="singleTop"
            android:taskAffinity=""
            android:theme="@style/LaunchTheme"
            android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
            android:hardwareAccelerated="true"
            android:windowSoftInputMode="adjustResize">
            <meta-data
                android:name="io.flutter.embedding.android.NormalTheme"
                android:resource="@style/NormalTheme" />
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
        <meta-data android:name="flutterEmbedding" android:value="2" />
    </application>
</manifest>
"""

LAUNCH_BACKGROUND = """<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/launch_background" />
</layer-list>
"""

COLORS = """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="launch_background">#101010</color>
</resources>
"""


def patch_manifest(android_dir: Path) -> None:
    manifest = android_dir / "app" / "src" / "main" / "AndroidManifest.xml"
    manifest.parent.mkdir(parents=True, exist_ok=True)
    manifest.write_text(MANIFEST, encoding="utf-8")

    root = ET.parse(manifest).getroot()
    application = root.find("application")
    if application is None:
        raise SystemExit("manifest is missing <application>")
    permissions = {
        element.get(f"{{{ANDROID_NS}}}name") for element in root.findall("uses-permission")
    }
    for permission in REQUIRED_PERMISSIONS:
        if permission not in permissions:
            raise SystemExit(f"manifest is missing {permission}")
    if application.get(f"{{{ANDROID_NS}}}usesCleartextTraffic") != "true":
        raise SystemExit("cleartext traffic was not enabled")
    if application.get(f"{{{ANDROID_NS}}}label") != APP_LABEL:
        raise SystemExit("launcher label was not applied")


def patch_resources(android_dir: Path) -> None:
    res = android_dir / "app" / "src" / "main" / "res"
    values = res / "values"
    values.mkdir(parents=True, exist_ok=True)
    (values / "colors.xml").write_text(COLORS, encoding="utf-8")
    drawable = res / "drawable"
    drawable.mkdir(parents=True, exist_ok=True)
    (drawable / "launch_background.xml").write_text(LAUNCH_BACKGROUND, encoding="utf-8")
    drawable_v21 = res / "drawable-v21"
    drawable_v21.mkdir(parents=True, exist_ok=True)
    (drawable_v21 / "launch_background.xml").write_text(LAUNCH_BACKGROUND, encoding="utf-8")


def copy_icons(android_dir: Path, icons_dir: Path) -> None:
    res = android_dir / "app" / "src" / "main" / "res"
    for density in ICON_DENSITIES:
        source = icons_dir / f"ic_launcher_{density}.png"
        if not source.exists():
            raise SystemExit(f"missing launcher icon: {source}")
        target_dir = res / f"mipmap-{density}"
        target_dir.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target_dir / "ic_launcher.png")


def patch_gradle(android_dir: Path) -> None:
    gradle_file = android_dir / "app" / "build.gradle.kts"
    if not gradle_file.exists():
        raise SystemExit(f"missing {gradle_file}")
    text = gradle_file.read_text(encoding="utf-8")
    if re.search(r"(?m)^\s*minSdk\s*=", text):
        text = re.sub(
            r"(?m)^(\s*)minSdk\s*=.*$",
            r"\1minSdk = maxOf(flutter.minSdkVersion, 24)",
            text,
            count=1,
        )
    else:
        raise SystemExit("could not find a minSdk setting to pin")
    gradle_file.write_text(text, encoding="utf-8")


def drop_template_test(project_dir: Path) -> None:
    """`flutter create` can drop a counter-app test that would break `flutter test`."""
    test_file = project_dir / "test" / "widget_test.dart"
    if not test_file.exists():
        return
    text = test_file.read_text(encoding="utf-8", errors="ignore")
    if "MyApp" in text or "MyHomePage" in text:
        test_file.unlink()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--android-dir", required=True, type=Path)
    parser.add_argument("--icons", required=True, type=Path)
    parser.add_argument("--project-dir", type=Path, default=None)
    args = parser.parse_args()

    android_dir: Path = args.android_dir.resolve()
    if not android_dir.is_dir():
        raise SystemExit(f"android dir not found: {android_dir}")
    project_dir = args.project_dir.resolve() if args.project_dir else android_dir.parent

    patch_manifest(android_dir)
    patch_resources(android_dir)
    copy_icons(android_dir, args.icons.resolve())
    patch_gradle(android_dir)
    drop_template_test(project_dir)

    print(f"prepared {android_dir} for {APP_LABEL}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
