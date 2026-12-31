#!/usr/bin/env python3
"""Prepare platform app icons from the owner-supplied logo.

The repository currently contains only the default Flutter icon assets.  This
script does not invent a logo: pass the original artwork with ``--source``.

Usage (from the repository root):

    python flutter/tool/prepare_app_icons.py --source path/to/logo.png --apply
    python flutter/tool/prepare_app_icons.py --verify

Rules:
* The source is never cropped or stretched.  Non-square artwork is centred on
  a square canvas with the original aspect ratio preserved.
* Android, Linux and Windows keep transparency.  iOS icons are flattened onto
  an opaque background because the App Store rejects alpha in app icons.
* iOS/macOS assets follow the existing Contents.json filenames and sizes;
  Windows builds a multi-resolution .ico; Android uses the existing mipmap
  densities; Linux writes the 512 px application icon used by .deb/AppImage.
* ``--verify`` checks dimensions, modes and that all build-time references
  exist.  It never modifies files.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

try:
    from PIL import Image, ImageOps
except ImportError:  # pragma: no cover
    raise SystemExit('Pillow is required: pip install Pillow')

ROOT = Path(__file__).resolve().parents[1]          # flutter/
REPO = ROOT.parent

IOS_DIR = ROOT / 'ios' / 'Runner' / 'Assets.xcassets' / 'AppIcon.appiconset'
MACOS_DIR = ROOT / 'macos' / 'Runner' / 'Assets.xcassets' / 'AppIcon.appiconset'
ANDROID_RES = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'
WINDOWS_ICO = ROOT / 'windows' / 'runner' / 'resources' / 'app_icon.ico'
LINUX_ICON = ROOT / 'packaging' / 'linux' / 'exam-trainer.png'
IN_APP_ICON = ROOT / 'assets' / 'branding' / 'app_logo.png'

ANDROID_SIZES = {
    'mipmap-mdpi': 48,
    'mipmap-hdpi': 72,
    'mipmap-xhdpi': 96,
    'mipmap-xxhdpi': 144,
    'mipmap-xxxhdpi': 192,
}
MACOS_SIZES = {
    'app_icon_16.png': 16,
    'app_icon_32.png': 32,
    'app_icon_64.png': 64,
    'app_icon_128.png': 128,
    'app_icon_256.png': 256,
    'app_icon_512.png': 512,
    'app_icon_1024.png': 1024,
}
WINDOWS_SIZES = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]


def _square_fit(img: Image.Image, size: int, background: tuple[int, int, int, int]) -> Image.Image:
    """Scale the artwork into a square without cropping or distorting it."""
    rgba = img.convert('RGBA')
    w, h = rgba.size
    side = max(w, h)
    canvas = Image.new('RGBA', (side, side), background)
    canvas.alpha_composite(rgba, ((side - w) // 2, (side - h) // 2))
    return canvas.resize((size, size), Image.Resampling.LANCZOS)


def _ios_files() -> list[tuple[Path, int]]:
    contents = json.loads((IOS_DIR / 'Contents.json').read_text(encoding='utf-8'))
    out = []
    for entry in contents.get('images', []):
        name = entry.get('filename')
        if not name:
            continue
        scale = float(str(entry.get('scale', '1x')).replace('x', ''))
        size = str(entry.get('size', '1024x1024'))
        base = float(size.split('x')[0])
        out.append((IOS_DIR / name, round(base * scale)))
    return sorted(set(out))


def _macos_files() -> list[tuple[Path, int]]:
    contents = json.loads((MACOS_DIR / 'Contents.json').read_text(encoding='utf-8'))
    out = []
    for entry in contents.get('images', []):
        name = entry.get('filename')
        if not name:
            continue
        scale = float(str(entry.get('scale', '1x')).replace('x', ''))
        base = float(str(entry.get('size', '16x16')).split('x')[0])
        out.append((MACOS_DIR / name, round(base * scale)))
    return sorted(set(out))


def validate_source(path: Path) -> Image.Image:
    if not path.is_file():
        raise SystemExit(f'Logo file not found: {path}')
    with Image.open(path) as img:
        img.load()
        if img.format not in ('PNG', 'WEBP', 'TIFF'):
            raise SystemExit(
                f'Unsupported source format {img.format}; supply a PNG (RGBA/RGB).'
            )
        if min(img.size) < 1024:
            raise SystemExit(
                f'Logo is {img.size[0]}x{img.size[1]}; at least 1024 px on the '
                'short side is required for store-quality icons.'
            )
        return img.copy()


def apply(source: Path, ios_background: str) -> None:
    img = validate_source(source)
    rgb = tuple(int(ios_background[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
    transparent = (0, 0, 0, 0)

    for path, size in _ios_files():
        flat = _square_fit(img, size, rgb).convert('RGB')
        path.parent.mkdir(parents=True, exist_ok=True)
        flat.save(path, 'PNG', optimize=True)
        print('iOS     ', path.relative_to(REPO), size)

    for path, size in _macos_files():
        icon = _square_fit(img, size, transparent)
        path.parent.mkdir(parents=True, exist_ok=True)
        icon.save(path, 'PNG', optimize=True)
        print('macOS   ', path.relative_to(REPO), size)

    for folder, size in ANDROID_SIZES.items():
        path = ANDROID_RES / folder / 'ic_launcher.png'
        path.parent.mkdir(parents=True, exist_ok=True)
        _square_fit(img, size, transparent).save(path, 'PNG', optimize=True)
        print('Android ', path.relative_to(REPO), size)

    WINDOWS_ICO.parent.mkdir(parents=True, exist_ok=True)
    base = _square_fit(img, 256, transparent)
    base.save(WINDOWS_ICO, format='ICO', sizes=WINDOWS_SIZES)
    print('Windows ', WINDOWS_ICO.relative_to(REPO), WINDOWS_SIZES)

    LINUX_ICON.parent.mkdir(parents=True, exist_ok=True)
    _square_fit(img, 512, transparent).save(LINUX_ICON, 'PNG', optimize=True)
    print('Linux   ', LINUX_ICON.relative_to(REPO), 512)

    IN_APP_ICON.parent.mkdir(parents=True, exist_ok=True)
    _square_fit(img, 512, transparent).save(IN_APP_ICON, 'PNG', optimize=True)
    print('In-app  ', IN_APP_ICON.relative_to(REPO), 512)
    print(
        '\nTo show the logo in the app, add this line under flutter: assets: in '
        'flutter/pubspec.yaml:\n    - assets/branding/app_logo.png'
    )


def verify() -> int:
    errors: list[str] = []

    def check(path: Path, sizes: list[tuple[int, int]], modes: tuple[str, ...] | None = None) -> None:
        if not path.is_file():
            errors.append(f'missing: {path.relative_to(REPO)}')
            return
        try:
            with Image.open(path) as im:
                if im.size not in sizes:
                    errors.append(
                        f'{path.relative_to(REPO)}: size {im.size} not in {sizes}'
                    )
                if modes is not None and im.mode not in modes:
                    errors.append(
                        f'{path.relative_to(REPO)}: mode {im.mode} not in {modes}'
                    )
        except Exception as exc:  # noqa: BLE001
            errors.append(f'{path.relative_to(REPO)}: unreadable ({exc})')

    for path, size in _ios_files():
        check(path, [(size, size)], ('RGB', 'P'))
    for path, size in _macos_files():
        check(path, [(size, size)])
    for folder, size in ANDROID_SIZES.items():
        check(ANDROID_RES / folder / 'ic_launcher.png', [(size, size)])
    check(LINUX_ICON, [(512, 512)])
    if not WINDOWS_ICO.is_file():
        errors.append(f'missing: {WINDOWS_ICO.relative_to(REPO)}')
    else:
        try:
            with Image.open(WINDOWS_ICO) as ico:
                sizes = {s for s in ico.info.get('sizes', set())}
                if not {(16, 16), (32, 32), (48, 48), (256, 256)}.issubset(sizes):
                    errors.append(
                        f'{WINDOWS_ICO.relative_to(REPO)}: sizes {sorted(sizes)} '
                        'lack 16/32/48/256'
                    )
        except Exception as exc:  # noqa: BLE001
            errors.append(f'{WINDOWS_ICO.relative_to(REPO)}: unreadable ({exc})')

    # Build-time references.
    refs = {
        ROOT / 'windows' / 'runner' / 'Runner.rc': 'resources\\\\app_icon.ico',
        ROOT / 'android' / 'app' / 'src' / 'main' / 'AndroidManifest.xml': '@mipmap/ic_launcher',
        ROOT / 'ios' / 'Runner' / 'Assets.xcassets' / 'AppIcon.appiconset' / 'Contents.json': 'Icon-App-1024x1024@1x.png',
        ROOT / 'macos' / 'Runner' / 'Assets.xcassets' / 'AppIcon.appiconset' / 'Contents.json': 'app_icon_1024.png',
        ROOT / 'packaging' / 'linux' / 'build_linux_packages.sh': 'exam-trainer.png',
    }
    for path, needle in refs.items():
        if not path.is_file() or needle not in path.read_text(encoding='utf-8', errors='replace'):
            errors.append(f'build reference missing: {path.relative_to(REPO)} -> {needle}')

    if errors:
        for err in errors:
            print('ERROR:', err, file=sys.stderr)
        return 1
    print('Icon assets and build references are complete.')
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--source', type=Path, help='original logo image (PNG recommended)')
    ap.add_argument('--apply', action='store_true', help='write generated icon assets')
    ap.add_argument('--verify', action='store_true', help='verify existing icon assets')
    ap.add_argument('--ios-background', default='#FFFFFF', help='opaque background for iOS icons')
    args = ap.parse_args()
    if args.apply:
        if not args.source:
            ap.error('--apply requires --source logo.png')
        apply(args.source, args.ios_background)
    if args.verify or not args.apply:
        return verify()
    return 0


if __name__ == '__main__':
    sys.exit(main())
