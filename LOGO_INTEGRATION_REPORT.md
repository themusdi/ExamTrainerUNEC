# Logo Integration Report

Date: 2027-01-02 (final validation follow-up)

## Status

**Integrated from the owner-supplied artwork.** The repository `main` branch contains
`docs/1798671118273.jpg` (commit `051aacc0`, 2048×2048 JPEG, navy tile with white
graduation cap, white “E” and blue check mark). The JPEG was decoded and converted to PNG
without cropping or stretching, then passed through the icon pipeline on 2027-01-02. All
platform icon assets now show this logo, and `prepare_app_icons.py --verify` passes.

The source JPEG is already on `main`; this PR branch contains the generated icons and the
in-app logo candidate. The generated in-app asset (`flutter/assets/branding/app_logo.png`)
is not declared in `pubspec.yaml` because the app has no logo widget yet; add the asset
line and a widget separately if in-app branding is wanted.

## Asset inventory after integration

| Target | Files | Size / format | Content | Build reference |
|---|---|---|---|---|
| Windows app + installer | `flutter/windows/runner/resources/app_icon.ico` | multi-icon `.ico` (16, 24, 32, 48, 64, 128, 256 px) | Owner logo, transparent background | `flutter/windows/runner/Runner.rc` (`IDI_APP_ICON`); Inno Setup `SetupIconFile=windows\\runner\\resources\\app_icon.ico` |
| Linux package/AppImage | `flutter/packaging/linux/exam-trainer.png` | 512×512 RGBA PNG | Owner logo, transparent background | `.deb` hicolor 512×512, AppImage root icon/`.DirIcon`, `.desktop` `Icon=exam-trainer` in `build_linux_packages.sh` |
| macOS app | `flutter/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_{16,32,64,128,256,512,1024}.png` | RGBA PNG, 16–1024 px | Owner logo, transparent background | `Contents.json` in the same asset set |
| Android launcher | `flutter/android/app/src/main/res/mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png` | 48/72/96/144/192 px RGBA PNG | Owner logo, transparent background | `AndroidManifest.xml`: `android:icon="@mipmap/ic_launcher"` |
| iOS app | `flutter/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-*.png` | 20–1024 px PNG; RGB (opaque white background) | Owner logo, opaque white background | `Contents.json` in the same asset set |
| In-app branding | `flutter/assets/branding/app_logo.png` | 512×512 RGBA PNG | Owner logo, transparent background | None yet; not in `pubspec.yaml` (no logo widget exists) |

## Source and command used

Source: `https://github.com/themusdi/ExamTrainerUNEC/blob/main/docs/1798671118273.jpg`
(2048×2048 RGB JPEG). The icon script accepts PNG/WebP/TIFF, so the JPEG was decoded and
saved as a PNG in `/tmp` (same pixels, no resize) before running:

```bash
python flutter/tool/prepare_app_icons.py --source /tmp/logo.png --apply --verify
```

Result: 15 iOS icons, 7 macOS icons, 5 Android launcher icons, one Windows `.ico`, the
Linux 512 px icon and the in-app 512 px candidate were written; verification reported
`Icon assets and build references are complete.`

## Pipeline

`flutter/tool/prepare_app_icons.py` (Pillow; no network) prepares all assets from a source
image:

```bash
python flutter/tool/prepare_app_icons.py --source path/to/logo.png --apply
python flutter/tool/prepare_app_icons.py --verify
```

Behaviour:

- Requires a PNG/WebP/TIFF source with at least 1024 px on the short side.
- Never crops or stretches artwork. Non-square artwork is centred on a square canvas; the
  original aspect ratio is preserved.
- iOS icons are flattened onto an opaque background (`--ios-background`, default white)
  because the App Store rejects alpha in app icons.
- Android, Linux, macOS and Windows keep transparency and use LANCZOS downscaling.
- Windows writes a multi-resolution `.ico` (16, 24, 32, 48, 64, 128, 256).
- Writes in-app candidate `flutter/assets/branding/app_logo.png` (512 px) and prints the
  `pubspec.yaml` asset line; it does not register an asset automatically.
- `--verify` checks dimensions, modes, ICO sizes and all build-time references.

## Verification performed

- `python3 flutter/tool/prepare_app_icons.py --source /tmp/logo.png --apply --verify`
  passed for all generated files and build references.
- Visually checked the source image and the generated 512×512 Linux icon: the logo is
  centred and not cropped or stretched.
- Checked build references for Windows (`Runner.rc`, Inno Setup), Linux (package script),
  macOS/iOS (`Contents.json`) and Android (`AndroidManifest.xml`).
- CI build jobs on the commit with the icons validate all platform bundles; check the
  latest `flutter` run on the PR head for their status.

## Optional follow-up

To show the logo inside the app, add:

```yaml
flutter:
  assets:
    - assets/branding/app_logo.png
```

and add a logo widget where wanted. No in-app logo widget exists yet, so this was not
enabled in this change.
