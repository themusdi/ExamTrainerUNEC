#!/usr/bin/env python3
"""Verify PDFium licence notices in the repository and in built artifacts.

Run from the flutter/ directory (or anywhere; paths are resolved from this file):

    python3 tool/verify_pdfium_notices.py --all

Exit code 0 means all checked copies match the authoritative files in
third_party/pdfium/ and manifest.json.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NOTICE_ROOT = ROOT / "third_party" / "pdfium"
ASSET_ROOT = ROOT / "assets" / "licenses" / "pdfium"
MANIFEST = NOTICE_ROOT / "manifest.json"


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    return sha256_bytes(path.read_bytes())


def fail(message: str) -> None:
    print(f"FAIL: {message}")
    raise SystemExit(1)


def expected_files() -> list[str]:
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    files = sorted(manifest["license_files"])
    if "pdfium.txt" not in files:
        fail("manifest does not list licenses/pdfium.txt")
    return files


def check_repo() -> list[str]:
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    files = expected_files()
    for name, info in sorted(manifest["license_files"].items()):
        src = NOTICE_ROOT / "licenses" / name
        dst = ASSET_ROOT / name
        if not src.is_file():
            fail(f"missing repository notice: {src.relative_to(ROOT)}")
        if sha256_file(src) != info["sha256"]:
            fail(f"repository notice changed: {src.relative_to(ROOT)}")
        if not dst.is_file():
            fail(f"missing Flutter asset copy: {dst.relative_to(ROOT)}")
        if dst.read_bytes() != src.read_bytes():
            fail(f"asset copy differs from repository notice: {name}")
    packaging = NOTICE_ROOT / "LICENSE.pdfium-binaries.txt"
    if not packaging.is_file():
        fail("missing LICENSE.pdfium-binaries.txt")
    if (ASSET_ROOT / packaging.name).read_bytes() != packaging.read_bytes():
        fail("asset copy of LICENSE.pdfium-binaries.txt differs")
    pubspec = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    if "assets/licenses/pdfium/" not in pubspec:
        fail("pubspec.yaml does not declare assets/licenses/pdfium/")
    print(f"PASS: repository notices ({len(files)} licence files + packaging licence)")
    return files + [packaging.name]


def check_bundle(kind: str, base: Path, files: list[str]) -> None:
    if kind == "android":
        check_apk(base, files)
        return
    prefixes = {
        "linux": ["data/flutter_assets/assets/licenses/pdfium/"],
        "windows": ["data/flutter_assets/assets/licenses/pdfium/"],
        "macos": [
            "Contents/Frameworks/App.framework/Resources/flutter_assets/assets/licenses/pdfium/"
        ],
        "ios": ["Frameworks/App.framework/flutter_assets/assets/licenses/pdfium/"],
    }
    prefix = prefixes[kind]
    for name in files:
        found = [base / p / name for p in prefix if (base / p / name).is_file()]
        if not found:
            fail(f"{kind} artifact is missing notice asset: {name} (looked under {prefix})")
        repo_file = (
            ASSET_ROOT / name
            if (ASSET_ROOT / name).is_file()
            else NOTICE_ROOT / name
        )
        if found[0].read_bytes() != repo_file.read_bytes():
            fail(f"{kind} notice differs from repository: {name}")
    print(f"PASS: {kind} artifact notices ({base})")


def check_apk(apk: Path, files: list[str]) -> None:
    prefix = "assets/flutter_assets/assets/licenses/pdfium/"
    with zipfile.ZipFile(apk) as zf:
        names = set(zf.namelist())
        for name in files:
            entry = prefix + name
            if entry not in names:
                fail(f"APK is missing notice asset: {entry}")
            repo_file = (
                ASSET_ROOT / name
                if (ASSET_ROOT / name).is_file()
                else NOTICE_ROOT / name
            )
            if zf.read(entry) != repo_file.read_bytes():
                fail(f"APK notice differs from repository: {name}")
    print(f"PASS: android artifact notices ({apk})")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--all", action="store_true", help="check every detected artifact")
    parser.add_argument("--linux-bundle", type=Path)
    parser.add_argument("--windows-dir", type=Path)
    parser.add_argument("--macos-app", type=Path)
    parser.add_argument("--ios-app", type=Path)
    parser.add_argument("--apk", type=Path)
    parser.add_argument("--no-artifacts", action="store_true")
    args = parser.parse_args()

    files = check_repo()
    if args.no_artifacts:
        return 0

    unknown = NOTICE_ROOT / "licenses"
    candidates: list[tuple[str, Path]] = []
    requested = [
        ("linux", args.linux_bundle),
        ("windows", args.windows_dir),
        ("macos", args.macos_app),
        ("ios", args.ios_app),
        ("android", args.apk),
    ]
    if any(path is not None for _, path in requested):
        for kind, path in requested:
            if path is not None:
                if not path.exists():
                    fail(f"{kind} artifact path does not exist: {path}")
                candidates.append((kind, path))
    elif args.all:
        auto = [
            ("linux", ROOT / "build/linux/x64/release/bundle"),
            ("windows", ROOT / "build/windows/x64/runner/Release"),
            ("macos", ROOT / "build/macos/Build/Products/Release/Exam Trainer.app"),
            ("ios", ROOT / "build/ios/iphoneos/Runner.app"),
            ("android", ROOT / "build/app/outputs/flutter-apk/app-release.apk"),
        ]
        candidates = [(kind, path) for kind, path in auto if path.exists()]
        if not candidates:
            print("NO ARTIFACTS FOUND: only repository notices were checked")
            return 0
    else:
        candidates = []
        print("note: no artifact flags given; use --all or an artifact path")

    for kind, path in candidates:
        check_bundle(kind, path, files)

    # Guard against stale extra files in the asset directory.
    extra = sorted(
        p.name
        for p in ASSET_ROOT.iterdir()
        if p.is_file() and p.name not in set(files)
    )
    if extra:
        fail(f"unexpected extra files in assets/licenses/pdfium: {extra}")
    if unknown and not (unknown / "pdfium.txt").is_file():
        fail("missing licenses/pdfium.txt")
    return 0


if __name__ == "__main__":
    sys.exit(main())
