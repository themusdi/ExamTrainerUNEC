# Exam Trainer 2.0.0+1 - M10 release notes (2026-12-27)

Flutter rewrite of Exam Trainer 2.0. This file is release preparation only: nothing was
committed, pushed, published or distributed.

## What is in this release candidate

- Complete Flutter feature set (M0-M10): PDF import/library, PDFium parsing and rendering,
  six exam modes, revision, bookmarks/notes, history, statistics, settings, help, PDF/CSV/JSON
  exports, clipboard text, backup/restore, Python v1 database compatibility and legacy settings
  import.
- M10 hardening: desktop window sizing/minimum size/centering clamped to the display work area
  and real fullscreen on Linux/Windows/macOS (`window_manager` 0.5.1 + `screen_retriever`);
  startup failure screen instead of silently starting empty; portable data folder next to the
  executable; Android/iOS picked PDFs copied atomically to app storage with SHA-256 names;
  macOS data-folder opening through a sandbox-safe native channel; Android app-specific external
  export fallback; unified application ID `com.examtrainer.examtrainer`; optional Android
  release signing with a `REQUIRE_RELEASE_SIGNING=1` guard; CI artifact upload and Linux native
  library checks; bundled Noto symbol/emoji/math fonts for UI glyphs; Azerbaijani text and
  symbol fallback verified in goldens.
- Release documentation: rewritten `flutter/README.md`, root README status, this release-note
  file, `flutter/THIRD_PARTY_NOTICES.md`, M10 section in `FLUTTER_MIGRATION_LOG.md` and
  `M10_FINAL_REPORT.md`.

## Artifacts verified in this environment

| Artifact | Result | Notes |
|---|---|---|
| Linux x64 release bundle | Built | `flutter/build/linux/x64/release/bundle/`, 41 MB, includes PDFium, SQLite, gate and window plugins |
| Android release APK | Built | `flutter/build/app/outputs/flutter-apk/app-release.apk`, 3 ABIs, **debug-signed - not publishable** |
| Windows release | Not built locally | CI matrix configured, not executed here |
| macOS release | Not built locally | CI matrix configured, not executed here |
| iOS release | Not built locally | CI matrix configured, not executed here |

## Installation and first run

- **Linux:** unpack the bundle and run `exam_trainer` (keep `lib/` and `data/` next to it).
  Data is in `~/.local/share/ExamTrainer` (or `$XDG_DATA_HOME/ExamTrainer`); an existing Python
  data folder is used in place and a `before-flutter` backup is written first.
- **Android:** install the APK (`adb install app-release.apk`) only for testing; the debug
  signature is not a store/release build.
- **Windows/macOS/iOS:** build with the commands in `flutter/README.md` on the matching OS;
  signing/notarization credentials are required for distribution.

## Verified vs unverified

Verified locally: full Flutter tests (623 passed, 2 skipped at M10; the 2 skips were the Python
cross-runtime database tests, rerun 22/22 with Python available during the RC1 audit),
`flutter analyze`, format check,
Linux and Android release builds and artifact inspection, PDFium download URLs/checksums for all
platforms, Python reference tests (39 OK), Flutter-vs-Python PDF report comparison, Linux
process launch under Xvfb (window geometry and data directory creation; pixels not rendered in
this VM).

Not verified: Windows/macOS/iOS execution, physical Android/iOS devices or emulators, all
platform pickers/clipboard/fullscreen/Back/lifecycle interactions, real-window visual runtime
on Linux, store signing/notarization and the wider real UNEC PDF corpus.

## Known issues

1. Android release APK built here uses the Android debug certificate; a real keystore and
   `REQUIRE_RELEASE_SIGNING=1` are needed for publication.
2. Windows, macOS and iOS are unbuilt/unrun locally; CI has not been executed for this change.
3. No physical device or emulator tests were performed (touch, system Back, iOS lifecycle,
   keyboard, real clipboards, pickers, share/save destinations).
4. Linux runtime rendering could not be inspected in this VM (no OpenGL under Xvfb); window
   creation, geometry and data files were verified.
5. Only one real UNEC PDF (`example/UNEC__1766473181.pdf`) is available; other producers,
   scanned/encrypted/very large real PDFs remain unverified in practice.
6. Mobile export uses the app support/documents folder when no save dialog is available; there
   is no share sheet. Android/iOS "Open data folder" is unsupported and shows the path.
7. PDF report export is vector with Noto Sans Regular/Bold; it is not pixel-identical to the
   Python Pillow report, has different page breaks, and notes containing symbol/emoji glyphs
   outside Noto Sans may show boxes.
8. Fullscreen under a real window manager (F11/Escape/auto-fullscreen) is verified by unit tests
   with a mocked window service, not end-to-end on a desktop.
9. WAL -> DELETE fallback exists and is covered by code/unit paths, but a forced WAL-unavailable
   filesystem on mobile/FAT32/network storage was not tested.
10. The PDFium binary's full third-party notice bundle is not yet assembled
    (`flutter/THIRD_PARTY_NOTICES.md`).
11. Firefox/Chrome/other store metadata, icons/screenshots and privacy declarations are not
    prepared; no release was published.

## Rollback

The Flutter app opens the same `exam_trainer.db` schema (v1) and `pdfs/`-style data as Python.
A pre-upgrade `before-flutter` backup is written to `backups/` on first open of a populated
database; Python can open that database/backup unchanged. To roll back, stop the Flutter app,
keep the data folder (or restore a file from `backups/`), and start the Python application.
No Python files were modified by M10.
