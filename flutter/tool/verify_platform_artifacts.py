#!/usr/bin/env python3
"""Verify a built Exam Trainer artifact for one platform.

Checks the launcher/app bundle, the required native libraries (PDFium, the
process-wide PDFium gate, sqlite3) and the bundled PDFium notice directory.
Exact notice coverage is checked separately by verify_pdfium_notices.py.

Run from flutter/:

    python tool/verify_platform_artifacts.py --platform linux --path build/linux/x64/release/bundle
    python tool/verify_platform_artifacts.py --platform windows --path build/windows/x64/runner/Release
    python tool/verify_platform_artifacts.py --platform macos --path "build/macos/Build/Products/Release/Exam Trainer.app"
    python tool/verify_platform_artifacts.py --platform ios --path build/ios/iphoneos/Runner.app
    python tool/verify_platform_artifacts.py --platform android --path build/app/outputs/flutter-apk/app-release.apk

This checks packaging only. It does not launch the app and does not prove
runtime/device behavior.
"""

from __future__ import annotations

import argparse
import sys
import zipfile
from pathlib import Path

NOTICE_FILE = "LICENSE.pdfium-binaries.txt"
MIN_NOTICE_FILES = 20


def fail(message: str) -> None:
    print(f"FAIL: {message}")
    raise SystemExit(1)


def find_named(root: Path, needle: str, *, want_dir: bool = False) -> list[Path]:
    needle = needle.lower()
    found = []
    for path in root.rglob("*"):
        if path.is_dir() == want_dir and needle in path.name.lower():
            found.append(path)
    return sorted(found)


def check_notice_dir(dirs: list[Path]) -> None:
    candidates = [d for d in dirs if (d / NOTICE_FILE).is_file()]
    if not candidates:
        fail(
            "bundled assets/licenses/pdfium notice directory with "
            f"{NOTICE_FILE} is missing (searched: {[str(d) for d in dirs]})"
        )
    notice_dir = candidates[0]
    files = [p for p in notice_dir.iterdir() if p.is_file()]
    if len(files) < MIN_NOTICE_FILES:
        fail(f"{notice_dir} has only {len(files)} notice files (expected >= {MIN_NOTICE_FILES})")
    print(f"OK notices: {notice_dir} ({len(files)} files)")


def require_files(root: Path, names: list[str]) -> None:
    for name in names:
        path = root / name
        if not path.exists():
            fail(f"missing {path}")
        print(f"OK {path}")


def verify_linux(root: Path) -> None:
    if not root.is_dir():
        fail(f"Linux bundle directory not found: {root}")
    require_files(
        root,
        [
            "exam_trainer",
            "lib/libpdfium.so",
            "lib/libsqlite3.so",
            "lib/libpdfrx_pdfium_gate.so",
            "lib/libflutter_linux_gtk.so",
            "data/flutter_assets/AssetManifest.bin",
            "data/flutter_assets/assets/licenses/pdfium/" + NOTICE_FILE,
        ],
    )
    check_notice_dir(find_named(root, "pdfium", want_dir=True))


def verify_windows(root: Path) -> None:
    if not root.is_dir():
        fail(f"Windows output directory not found: {root}")
    require_files(
        root,
        [
            "exam_trainer.exe",
            "pdfium.dll",
            "pdfrx_pdfium_gate.dll",
            "sqlite3.dll",
            "data/flutter_assets/assets/licenses/pdfium/" + NOTICE_FILE,
        ],
    )
    check_notice_dir(find_named(root, "pdfium", want_dir=True))


def verify_apple(root: Path, platform: str) -> None:
    if root.suffix != ".app" or not root.is_dir():
        fail(f"{platform} .app bundle not found: {root}")
    # macOS bundles keep Info.plist and Frameworks under Contents/; iOS bundles
    # keep them at the .app root.
    contents = root / "Contents" if (root / "Contents").is_dir() else root
    if not (contents / "Info.plist").is_file():
        fail(f"missing {contents / 'Info.plist'}")
    frameworks = contents / "Frameworks"
    if not frameworks.is_dir():
        fail(f"missing Frameworks directory: {frameworks}")
    if not (frameworks / "PDFium.framework").exists() and not find_named(frameworks, "pdfium"):
        fail(f"missing PDFium.framework / PDFium library under {frameworks}")
    print("OK PDFium framework/library present in Frameworks")
    sqlite = find_named(root, "sqlite3")
    if not sqlite:
        fail(f"missing bundled sqlite3 library under {root}")
    print("OK sqlite3:", sqlite[0])
    gate = find_named(root, "pdfrx_pdfium_gate")
    if not gate:
        fail(f"missing bundled pdfrx_pdfium_gate library under {root}")
    print("OK pdfium gate:", gate[0])
    check_notice_dir(find_named(root, "pdfium", want_dir=True))
    flutter_framework = "FlutterMacOS.framework" if platform == "macos" else "Flutter.framework"
    for name in (flutter_framework, "App.framework"):
        if not (frameworks / name).exists():
            fail(f"missing {frameworks / name}")


def verify_android(apk: Path) -> None:
    if not apk.is_file():
        fail(f"APK not found: {apk}")
    with zipfile.ZipFile(apk) as z:
        names = z.namelist()
        if "AndroidManifest.xml" not in names:
            fail("AndroidManifest.xml missing from APK")
        abis = sorted({n.split("/")[1] for n in names if n.startswith("lib/") and n.count("/") >= 2})
        if "arm64-v8a" not in abis:
            fail(f"arm64-v8a missing from APK ABIs: {abis}")
        for abi in abis:
            for lib in ("libpdfium.so", "libsqlite3.so", "libpdfrx_pdfium_gate.so"):
                entry = f"lib/{abi}/{lib}"
                if entry not in names:
                    fail(f"missing {entry} in APK")
                print(f"OK {entry} ({z.getinfo(entry).file_size} bytes)")
        notices = [
            n for n in names
            if n.startswith("assets/flutter_assets/assets/licenses/pdfium/")
            and not n.endswith("/")
        ]
        if not any(n.endswith("/" + NOTICE_FILE) for n in notices):
            fail(f"bundled {NOTICE_FILE} missing from APK")
        if len(notices) < MIN_NOTICE_FILES:
            fail(f"APK has only {len(notices)} PDFium notice files (expected >= {MIN_NOTICE_FILES})")
        print(f"OK notices in APK: {len(notices)} files")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--platform", required=True, choices=["linux", "windows", "macos", "ios", "android"]
    )
    parser.add_argument("--path", required=True)
    args = parser.parse_args()
    path = Path(args.path)
    print(f"== verify_platform_artifacts: {args.platform}: {path} ==")
    if args.platform == "linux":
        verify_linux(path)
    elif args.platform == "windows":
        verify_windows(path)
    elif args.platform == "android":
        verify_android(path)
    else:
        verify_apple(path, args.platform)
    print(f"PASS: {args.platform} artifact packaging checks")
    return 0


if __name__ == "__main__":
    sys.exit(main())
