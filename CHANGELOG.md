# Changelog

## 3.0.0-rc1 - 2026-12-28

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
