# Known Limitations and Owner Actions

Latest published release: `v3.0.0-rc1` (prerelease). Stable `v3.0.0` is not published. This
document lists what is not yet verified or complete. Passing CI build checks does not prove
runtime or device behavior.

A signed release workflow is implemented for all platforms, but it has not run with real
credentials. See [SIGNING.md](SIGNING.md) and [SECURITY.md](SECURITY.md).

## Platform and installer limitations

- **Windows installer:** the published RC1 installer is unsigned; Windows SmartScreen warns.
  CI checks silent install, reinstall, Start Menu shortcut and uninstall with data preservation,
  but the GUI has not been manually reviewed on a physical Windows desktop. The new release
  workflow signs the app, DLLs, installer and uninstaller when Windows certificate secrets are
  configured; it has not run with a real certificate yet. The installer does **not** bundle a
  separate Microsoft Visual C++ redistributable; clean-machine testing must confirm the VC++
  runtime is present, and the redistributable should be bundled before stable release if needed.
- **Linux packages:** AppImage and `.deb` include PDFium, SQLite, the PDFium gate, fonts and
  notices. They require a GTK 3/X11 desktop; the `.deb` declares system dependencies. AppImage
  needs FUSE unless run with `--appimage-extract-and-run`. Packages target Ubuntu 22.04 / glibc
  2.35+. The AppImage tool is pinned by SHA-256. Release checksums and GPG signing are implemented
  but need the owner's GPG key. Clean-distro desktop, Wayland, GPU and native file-picker checks
  remain limited.
- **macOS DMG:** the published RC1 DMG was built and mounted in CI but is unsigned and **not
  notarized**. The release workflow now signs with Developer ID, enables Hardened Runtime,
  notarizes, staples and checks Gatekeeper, but it needs Apple credentials and has not run yet.
- **Android APK/AAB:** validation builds use an ephemeral test key, never the Android Debug key.
  The signed release workflow builds APK and AAB with the production keystore and pins
  `ANDROID_CERT_SHA256`; environment secrets are required, and it has not run yet. No
  physical-device installation, system file picker, share/save or upgrade test was performed.
- **iOS:** validation builds produce only an unsigned zip. The release workflow archives and
  exports a signed IPA using an Apple Distribution certificate and provisioning profile, but it
  needs owner credentials and has not run yet. App Store Connect upload remains an owner action.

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
- **Residual dependency advisory:** Pillow 13.0.0 (pinned) still has OSV advisory
  `GHSA-rr9w-vmjp-9cg9` with no fixed release. It affects `ImageMath` integer divide/modulo; Exam
  Trainer does not use that code. The advisory is documented and narrowly ignored in
  `osv-scanner.toml`; remove the ignore when a fix is released.
- **macOS startup delay:** available CI timestamps point to queueing/cancellation, not app
  startup; no one-hour delay was reproduced. A real-Mac trace is still needed if it recurs.
  Details are in [RELEASE.md](RELEASE.md#macos-startup-delay-investigation).

## Stable `v3.0.0` requirements

Before promoting a stable `v3.0.0` release, complete these owner actions:

- Create the protected `release` environment with required reviewers and environment secrets from
  [SIGNING.md](SIGNING.md) for Windows, macOS, Android, iOS, and GPG.
- Push the version tag and approve the signed release workflow; verify every artifact with the
  commands in [SIGNING.md](SIGNING.md). Do not publish a stable release without explicit owner
  approval.
- Upload the signed Android AAB to Google Play and the signed iOS IPA to TestFlight/App Store
  Connect, and complete store metadata and review.
- Real-device checks on Android and iOS, and at least one clean-machine install and manual
  walkthrough per desktop platform.
- Windows Visual C++ runtime verification on a clean machine, and bundling the redistributable
  if it is missing.
- Wider real UNEC PDF corpus validation and any required legal review.
- Explicit owner acceptance of the remaining limitations.
