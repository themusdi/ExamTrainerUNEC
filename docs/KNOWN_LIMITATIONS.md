# Known Limitations and Owner Actions

Latest published release: `v3.0.0-rc1` (prerelease). Stable `v3.0.0` is not published. This
document lists what is not yet verified or complete. Passing CI build checks does not prove
runtime or device behavior.

A signed release workflow is implemented for all platforms, but it has not run with real
credentials. See [SIGNING.md](SIGNING.md) and [SECURITY.md](SECURITY.md).

## Platform and installer limitations

- **Windows installer:** the published RC1 installer is unsigned; Windows SmartScreen warns.
  CI checks silent install, reinstall, Start Menu shortcut, uninstall with data preservation,
  and starts the installed executable on the GitHub Windows runner. The GUI has not been
  manually reviewed on a physical Windows desktop, and the runner is not a clean end-user
  machine. The release workflow signs the app, DLLs, installer and uninstaller when Windows
  certificate secrets are configured; it has not run with a real certificate yet. The installer
  does **not** bundle a separate Microsoft Visual C++ redistributable; clean-machine testing
  must confirm the VC++ runtime is present, and the redistributable should be bundled before
  stable release if needed.
- **Linux packages:** AppImage and `.deb` include PDFium, SQLite, the PDFium gate, fonts and
  notices. They require a GTK 3/X11 desktop; the `.deb` declares system dependencies. AppImage
  needs FUSE unless run with `--appimage-extract-and-run`. Packages target Ubuntu 22.04 / glibc
  2.35+. The AppImage tool is pinned by SHA-256. CI installs the `.deb` system-wide, launches
  `/usr/bin/exam-trainer` under Xvfb, removes the package, and launches the AppImage through
  its runtime with extract-and-run under Xvfb. Release checksums and GPG signing are implemented
  but need the owner's GPG key. Clean-distro desktop, Wayland, GPU and native file-picker checks
  remain limited.
- **macOS DMG:** the published RC1 DMG is Intel-only, unsigned and **not notarized**. CI now
  builds a universal app (`x86_64` + `arm64`), verifies both slices in every Mach-O, creates a
  `-macos-universal.dmg`, copies the app out like an Applications install and launches it on
  the GitHub macOS runner. A physical Mac manual walkthrough is still required. The release
  workflow signs with Developer ID, enables Hardened Runtime, notarizes, staples and checks
  Gatekeeper, but it needs Apple credentials and has not run yet.
- **Android APK/AAB:** validation builds use an ephemeral test key, never the Android Debug key.
  CI runs the Home -> Settings integration workflow on an Android 15 emulator, then installs
  and launches the release APK and checks that it stays in the resumed state without a fatal
  exception. Physical-device installation, system file picker, share/save and upgrade tests
  were not performed. The signed release workflow builds APK and AAB with the production
  keystore and pins `ANDROID_CERT_SHA256`; environment secrets are required, and it has not run
  yet.
- **iOS:** validation builds produce only an unsigned zip. CI uses Xcode 26.3 with the
  matching iOS 26.2 simulator runtime and runs the Home -> Settings integration workflow,
  which builds, installs and launches the debug app through the Flutter test runner. A
  standalone `simctl launch` of a debug build exits without a debugger/VM-service connection,
  so that is not used as a pass criterion. Xcode 16.4 cannot build the app because
  `superwall-ios` requires Swift tools 6.2, and Xcode 26.3 with the older iOS 18 runtime hung
  or failed to launch the app. The CI job also applies the upstream flutter/flutter#193142
  fix to the Flutter 3.50 tool because it can miss the Dart VM Service line on the simulator
  log stream (flutter/flutter#181771). #193142 was merged upstream on 2026-10-15; no stable
  Flutter release tag with the fix was available when this was checked. Remove
  `tool/patch_flutter_ios_log_stream.py` and its CI step when `FLUTTER_VERSION` contains the
  fix (`logReader._ready.future` in `simulators.dart`); until then the script is a no-op on
  already-patched source and fails on unexpected source. No physical-device test was
  performed. The release workflow archives and exports a signed IPA using an Apple
  Distribution certificate and provisioning profile, but it needs owner credentials and has
  not run yet. App Store Connect upload remains an owner action.

## Application limitations and compatibility

- **Application logo:** the repository still contains the default Flutter icon assets (Windows
  `.ico`, Linux 512 px PNG, macOS AppIcon set, Android mipmap set, iOS AppIcon set). A logo
  image was shown in the validation chat, but it was not available as a file in the workspace,
  so it could not be processed without guessing its pixels. `flutter/tool/prepare_app_icons.py`
  prepares every platform asset from a supplied PNG without cropping or stretching; run it with
  `--source logo.png --apply` after adding the original artwork. In-app branding is prepared at
  `flutter/assets/branding/app_logo.png` by the same script, but is not enabled until the real
  file is provided.
- **PDF format detection:** the original `12.` + `•`/`√` layout is preserved. A legacy `•`-only
  PDF with no `√` is refused with a specific error; the old parser imported it with every answer
  marked wrong. The new profiles support check/cross marks, filled/empty circles or boxes,
  lettered options with marks and staggered columns. These cases are refused with a clear error:
  colour/highlight-only answers, drawn shapes that are not text, multiple correct markers in one
  question, options with no correctness mark, non-increasing question numbers, and side-by-side
  columns whose text lines are merged onto one extracted line. See
  `PDF_FORMAT_COMPATIBILITY_REPORT.md`.
- **Update checker:** checks GitHub Releases over HTTPS only when Settings is opened and the
  action is used, or once per 24 hours in the background after startup. It never downloads or
  installs files. iOS links to the release page/App Store because an IPA cannot be installed
  directly. Desktop assets must name the current architecture; an arch-neutral desktop file is
  not assumed to fit. The latest published `v3.0.0-rc1` macOS DMG is Intel-only and has no
  architecture token, so it is not offered as a direct download. The next release builds
  `-macos-universal.dmg` with both `x86_64` and `arm64`; the update checker offers an explicit
  `universal` asset to both architectures. ARM Linux still gets the release page. GitHub rate
  limits and offline mode show a friendly message on manual checks and are ignored by the
  background check.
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
- Physical-device checks on Android and iOS, and at least one clean-machine install and manual
  walkthrough per desktop platform. CI runner, emulator and simulator smokes are complete and do
  not replace these checks.
- Windows Visual C++ runtime verification on a clean machine, and bundling the redistributable
  if it is missing.
- Wider real UNEC PDF corpus validation and any required legal review.
- Explicit owner acceptance of the remaining limitations.
