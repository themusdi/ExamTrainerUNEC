# Known Limitations and Owner Actions

Current testing release: `v3.0.0-rc1` (prerelease). This document lists what is not yet
verified or complete. Passing CI build checks does not prove runtime or device behavior.

## Platform and installer limitations

- **Windows installer:** built with Inno Setup; unsigned (no Authenticode certificate). SmartScreen
  warns. CI checks silent install, reinstall, Start Menu shortcut and uninstall with data
  preservation, but the GUI has not been manually reviewed on a physical Windows desktop in this
  phase. The installer does **not** bundle a separate Microsoft Visual C++ redistributable;
  clean-machine testing must confirm the VC++ runtime is present, and the redistributable should
  be bundled before stable release if a clean machine lacks it.
- **Linux packages:** AppImage and `.deb` are built; installers include PDFium, SQLite, the
  PDFium gate, fonts and notices. They require a GTK 3/X11 desktop; the `.deb` declares system
  dependencies. AppImage needs FUSE unless run with `--appimage-extract-and-run`. AppImage and
  `.deb` are built on Ubuntu 22.04 for a glibc 2.35 baseline; older distributions are not
  supported. Clean-distro desktop, Wayland, GPU and native file-picker checks remain limited.
- **macOS DMG:** built and verified by mounting in CI; unsigned and **not notarized**. Apple
  Developer ID signing, hardened runtime/notarization and Gatekeeper acceptance on a real Mac
  are owner actions.
- **Android APK:** production signing works only when the repository secrets
  `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and
  `ANDROID_KEY_PASSWORD` are configured. Without them, CI uses an ephemeral test key. No
  physical-device installation, system file picker, share/save or upgrade-from-production test
  was performed.
- **iOS:** only an unsigned release build zip is produced. App Store/TestFlight distribution
  requires an Apple Developer team, signing certificate, provisioning profile, signed archive
  and App Store Connect metadata; none are in the repository.

## Application limitations and compatibility

- **Real UNEC PDF corpus:** only one real UNEC exam PDF baseline was available earlier. The
  public repository does not redistribute it. Additional permitted real PDFs are still required
  for parser and compatibility coverage. Use synthetic fixtures such as
  `flutter/test/fixtures/pdf/sample_40.pdf` for testing.
- **PDF export:** report export includes fonts for symbols, emoji and mathematics, but
  real-device save/viewer checks, exotic glyphs and exact page-break parity with the older Python
  exporter are not proven. Pixel parity is not claimed.
- **Data migration:** automated migration tests cover SQLite upgrades and Python-to-Flutter
  compatibility, including backups. Real-device upgrade and power-loss recovery tests remain.
- **Desktop integration:** native file pickers, fullscreen/clipboard behavior and GPU/Wayland
  desktops are not fully verified across all desktop environments.
- **Mobile export:** saves use platform dialogs where supported, with app-folder fallback; there
  is no share sheet.
- **Legal review:** PDFium notices and third-party licences are bundled and checked
  automatically. External legal review for store distribution is still recommended.

## Stable `v3.0.0` requirements

Before promoting a stable `v3.0.0` release, complete these owner actions:

- Production signing for Android, Windows and Apple platforms, including macOS notarization.
- Real-device checks on Android and iOS, and at least one clean-machine install and manual
  walkthrough per desktop platform.
- Windows Visual C++ runtime verification on a clean machine, and bundling the redistributable
  if it is missing.
- Wider real UNEC PDF corpus validation and any required legal review.
- Explicit owner acceptance of the remaining limitations.
