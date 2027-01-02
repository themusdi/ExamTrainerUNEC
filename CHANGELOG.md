# Changelog

## 3.0.0 - Unreleased (not published)

Security, CI/CD, signing, and release-engineering work. No stable `v3.0.0` release is published.
`v3.0.0-rc1` remains unchanged.

### Final real-world validation and release preparation

- Added clean-install launch smokes to CI: system-wide Linux `.deb` install and AppImage
  runtime launch under Xvfb, Windows installed-app launch, and macOS copy-from-DMG launch.
- Added an Android 15 emulator job (release APK install/launch plus Home -> Settings
  integration workflow) and an iOS simulator job (build, install, launch and Home -> Settings
  integration workflow through the Flutter test runner).
- Fixed an Android release startup crash under AGP 9: R8 stripped the generated Room
  `WorkDatabase_Impl` constructor that WorkManager reflects on through AndroidX Startup. Added
  keep rules in `android/app/proguard-rules.pro` and referenced them from the release build
  type. The release APK now stays resumed on the Android 15 emulator and the integration test
  passes.
- Fixed the phone-width Home -> Settings integration assertion: the phone app bar shows the
  destination label, so the test checks the app name with `textContaining` against the welcome
  heading.
- Pinned the iOS simulator job to Xcode 26.3 with its matching iOS 26.2 simulator runtime.
  Xcode 26.3 with the older iOS 18 runtime hung or failed to launch the app, and Xcode 16.4
  cannot resolve `superwall-ios`, which requires Swift tools 6.2. Raised the boot and job
  timeouts.
- Worked around the Flutter 3.50 iOS simulator log-stream race (flutter/flutter#181771) in CI:
  `tool/patch_flutter_ios_log_stream.py` applies the upstream flutter/flutter#193142 fix to
  the installed Flutter tool and rebuilds its snapshot before the integration test. The patch
  changes exactly the lines of the upstream fix and is a no-op once Flutter includes it;
  remove the script and CI step when `FLUTTER_VERSION` contains flutter/flutter#193142. The job
  stops and retries a launch that produces no test output for three minutes after
  `Xcode build done`, and reboots the simulator before a retry. The Android integration step
  retries an ADB/tool startup failure.
- Made the macOS DMG universal: release builds are checked slice-by-slice for `x86_64` and
  `arm64`, the asset is named `-macos-universal.dmg`, and the update checker offers an explicit
  `universal` asset to Intel and Apple Silicon only.
- Documented Android 8.0 (API 26) as the real minimum version, matching the Superwall SDK.
- Updated release-readiness reports with PR, CI, signing and remaining-blocker evidence.

### Validation and hardening milestone

- Re-checked the original parser and every historical fixture. All fixtures that produced a
  usable answer key still parse identically. Legacy `•`-only PDFs without `√` are intentionally
  rejected with a specific error instead of importing an empty answer key.
- Added legacy regression fixtures for fonts, spacing, numbering, marker positions and
  multi-page order, with Python/Dart parity references.
- Hardened SemVer validation, strict architecture matching (including x86_64 vs x86), 2 MiB
  streaming response limit, primary/secondary GitHub rate-limit detection, HTTPS-only release
  and asset URLs, and local HTTP tests.
- Named the macOS release asset `-macos-x64.dmg` so the update checker never offers it to
  Apple Silicon; the release workflow checks the binary architecture before packaging.

### Product quality milestone

- Added evidence-based PDF format profiles for check/cross marks, filled/empty circles or boxes,
  lettered options with marks and clearly separated columns. Ambiguous or unsupported layouts
  now raise clear errors instead of a guessed answer key. Parser cache version bumped to 2.
- Added a cross-platform update checker for stable GitHub Releases with a manual Settings
  action, non-blocking daily startup check, semantic versioning, architecture-aware asset
  selection, release-page fallback and HTTPS-only links. No automatic installation.
- Added icon preparation and verification tooling for all platforms.
- Applied the owner-supplied logo (`docs/1798671118273.jpg` on `main`, 2048×2048 JPEG) to all
  Windows, Linux, macOS, Android and iOS icons, and generated the 512 px in-app logo
  candidate; `prepare_app_icons.py --verify` passes. The in-app asset is not declared in
  `pubspec.yaml` because the app has no logo widget yet.
- Updated Settings golden, tests, README, SECURITY and KNOWN_LIMITATIONS.

### Security fixes

- Neutralised CSV formula injection in Python and Flutter exports; added tests.
- Validated SHA-256 digests before building parse-cache paths; invalid stored digests are rehashed.
- Sanitised export fallback filenames against path traversal, control characters, and Windows
  reserved device names.
- Marked the non-security SHA-1 question fingerprint with `usedforsecurity=False` and documented
  allowlisted SQL identifiers flagged by Bandit.
- Pinned Python runtime dependencies, including Pillow 13.0.0, which fixes 84 OSV advisories.
- Pinned and SHA-256-verified the AppImageKit `appimagetool` download.
- Disabled Android backup and cleartext traffic; enabled macOS Hardened Runtime.
- Added unit tests for CSV neutralisation, cache-path validation, invalid known hashes, and save
  filename sanitisation.

### CI/CD and release integrity

- Split pull-request validation from signed release builds; PR workflows have no signing secrets.
- Added a protected `release` environment workflow for signed Linux, Windows, macOS, Android and
  iOS builds, with tag/version/build-number validation and no release overwrite or `--clobber`.
- Pinned all third-party actions to commit SHAs, minimized permissions, added concurrency limits
  and timeouts.
- Added Gitleaks, OSV-Scanner, Bandit, CodeQL, and Dependabot; documented Trivy and Semgrep local
  checks.
- Added independent SHA-256 verification, GPG-signed checksums, and build provenance attestations.
- Version bumped to `3.0.0+3` (build 3, above frozen RC1 build 2).

### Signing integration (credentials required to run)

- Windows Authenticode signing and verification of binaries, installer, and uninstaller.
- macOS Developer ID signing, Hardened Runtime, notarization, stapling, and Gatekeeper checks.
- Android APK/AAB production signing with pinned certificate SHA-256.
- iOS archive/export of a signed IPA with profile/team verification.
- Linux GPG checksum signing, public-key export, and independent verification.

### Documentation

- Added [docs/SECURITY.md](docs/SECURITY.md), [docs/SIGNING.md](docs/SIGNING.md), and
  [docs/RELEASE.md](docs/RELEASE.md); updated install, development, and limitation guides.
- Preserved the Phase 0 audit documents under `docs/audit/` as historical baseline material.

## 3.0.0-rc1 - 2026-12-29

First installer-testing prerelease. This is not a stable release.

### Product

- Flutter application version updated to **3.0.0** (build number 2) with the same six exam modes,
  PDF library, revision lists, bookmarks/notes, history, statistics, exports, autosave/resume
  and SQLite/Python-compatible data layout as the Flutter migration.
- No Python, Flutter, Dart or pip installation is required by the distributed application.
- Existing user data locations and database migration behavior are unchanged.

### Installers and distribution

- **Windows:** Inno Setup `.exe` installer with Start Menu/optional Desktop shortcut, per-user
  default installation and uninstaller. Updates and uninstall preserve user data.
- **Linux:** AppImage and `.deb` packages with bundled PDFium, SQLite and PDFium gate, desktop
  entry, application icon, launcher and third-party notices.
- **macOS:** `.dmg` containing `Exam Trainer.app` and Applications shortcut. Unsigned and not
  notarized.
- **Android:** release APK with CI production-signing support through repository secrets and an
  ephemeral test-key fallback when secrets are absent.
- **iOS:** unsigned release build zip for CI archival; signing for App Store/TestFlight remains
  an owner action.
- Release assets include `SHA256SUMS.txt`; CI builds, packages, checks native libraries/notices
  and verifies installer behavior where the runner supports it.

### Documentation and repository

- Rewrote the user-facing README with installer instructions and platform status.
- Added installation, development, release-checklist and known-limitations documentation under
  `docs/`.
- Removed obsolete internal milestone reports, migration logs, RC1 audit reports, screenshots
  and development-only verification logs from the public repository.
- Retained PDFium notices, third-party notices, tests, source, CI workflows and Python reference
  code/tests.

### Known issues

- Installers are test builds: Windows/macOS signing and notarization, Android production signing
  and iOS distribution credentials are not configured in the repository.
- Real-device Android/iOS testing, clean-machine desktop checks and a wider real UNEC PDF corpus
  remain owner actions. See `docs/KNOWN_LIMITATIONS.md`.

## 2.0.0

Python + Tkinter release (reference implementation) with PDF question-bank parsing, six exam
modes, revision, bookmarks/notes, history, statistics, exports and SQLite storage.

## 1.0.0

Initial Exam Trainer desktop application.
