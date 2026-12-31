# Logo Integration Report

Date: 2026-12-31
Branch: `feature/superwall-integration` (PR #5)

## Status

**The owner-supplied logo is not in the repository.** Nothing was invented or replaced.
Every application icon asset in the repository is still the default Flutter icon
(the blue Flutter mark).

The icon integration pipeline, validation and build-reference checks are ready.
When the original logo file is provided, run one command to generate every platform asset.

## Asset inventory found in the repository

| Target | Files | Size / format | Current content | Build reference |
|---|---|---|---|---|
| Windows app + installer | `flutter/windows/runner/resources/app_icon.ico` | multi-icon `.ico`, 10 images (256 down to 48/32/16 px, mixed RGBA/4-bit) | Flutter logo | `flutter/windows/runner/Runner.rc` (`IDI_APP_ICON`); Inno Setup `SetupIconFile=windows\runner\resources\app_icon.ico` |
| Linux package/AppImage | `flutter/packaging/linux/exam-trainer.png` | 512×512 RGBA PNG | Flutter logo on white rounded tile | `.deb` hicolor 512×512, AppImage root icon/`.DirIcon`, `.desktop` `Icon=exam-trainer` in `build_linux_packages.sh` |
| macOS app | `flutter/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_{16,32,64,128,256,512,1024}.png` | RGBA PNG, 16–1024 px | Flutter logo on white rounded tile | `Contents.json` in the same asset set |
| Android launcher | `flutter/android/app/src/main/res/mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png` | 48/72/96/144/192 px indexed PNG | Flutter logo | `AndroidManifest.xml`: `android:icon="@mipmap/ic_launcher"` |
| iOS app | `flutter/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-*.png` | 20–1024 px PNG; 1024 px is RGB (opaque) | Flutter logo on white | `Contents.json` in the same asset set |
| In-app branding | none | — | no logo asset or logo widget exists | none |

There is no file matching `logo`, `brand`, or a supplied image anywhere in tracked files
or the working tree. The only other image files are test goldens, packaging screenshots
and the private real-PDF baseline.

## Pipeline added

`flutter/tool/prepare_app_icons.py` (Pillow; no network) prepares all assets from a
source image:

```bash
python flutter/tool/prepare_app_icons.py --source path/to/logo.png --apply
python flutter/tool/prepare_app_icons.py --verify
```

Behaviour:

- Requires a PNG/WebP/TIFF source with at least 1024 px on the short side.
- Never crops or stretches artwork. Non-square artwork is centred on a square canvas;
  the original aspect ratio is preserved.
- iOS icons are flattened onto an opaque background (`--ios-background`, default white)
  because the App Store rejects alpha in app icons.
- Android, Linux, macOS and Windows keep transparency and use LANCZOS downscaling.
- Windows writes a multi-resolution `.ico` (16, 24, 32, 48, 64, 128, 256).
- Writes in-app candidate `flutter/assets/branding/app_logo.png` (512 px) and prints the
  `pubspec.yaml` asset line, but does **not** register an asset that does not exist yet.
- `--verify` checks dimensions, modes, ICO sizes and all build-time references.

## Verification performed

- `python3 flutter/tool/prepare_app_icons.py --verify` passes for the current files
  and build references.
- Inspected the existing icons visually and with Pillow: all are Flutter defaults.
- Checked build references for Windows (`Runner.rc`, Inno Setup), Linux (package script),
  macOS/iOS (`Contents.json`) and Android (`AndroidManifest.xml`).

## Required from the user

Provide the original logo file, preferably:

- square PNG, 1024×1024 px or larger, sRGB;
- transparent background for a round/free-form mark, or an opaque square tile;
- not a screenshot; no rounded corners or drop shadow added to iOS artwork (the platform
  applies its own mask);
- ideally also the source vector (SVG/AI/PDF) if available.

After the file is supplied: run the script with `--apply --verify`, add the in-app
branding asset to `pubspec.yaml` (and a small logo widget if desired), rebuild, and
regenerate any UI goldens that show the logo.
