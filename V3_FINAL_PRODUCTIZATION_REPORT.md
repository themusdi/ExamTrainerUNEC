# Final Productization Report — Exam Trainer 3.0.0

**Report date:** 2026-12-29
**Target stable version:** `v3.0.0` (not published)
**Published testing prerelease:** `v3.0.0-rc1` — https://github.com/themusdi/ExamTrainerUNEC/releases/tag/v3.0.0-rc1
**Release ID:** `502450679` (prerelease, not draft)
**Release tag target:** `5da950d18cf561cdcff88530af1914d6220ee7cd`
**Final asset build/refresh run:** https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52534545742 (commit `bef543b`, workflow-only follow-up to `5da950d`)

> **Version correction applied:** All active product, installer, workflow and documentation version references use **3.0.0** / **3.0.0-rc1**. Historical `v2.0.0-rc1` release, tag and assets were not modified. Its release ID remains `500876143`, and tag `v2.0.0-rc1` remains at `fe100374506bcd29237d0f4492b4dd9338bf5a68`. Historical `2.0.0` changelog entries and the existing branch name `release/2.0.0-rc1` are intentionally retained; the release workflow publishes `v3.0.0-rc1` from that existing release branch.

---

## 1. Repository cleanup summary

- Removed internal development history from the public tree: M0–M10 implementation reports, migration logs/plans, RC1 audit and verification reports, QA/checklist drafts, old audit/risk reports, feature inventory, and captured verification artifacts.
- Rewrote public documentation for ordinary users: clean `README.md`, `CHANGELOG.md`, and `docs/{INSTALL,DEVELOPMENT,RELEASE_CHECKLIST,KNOWN_LIMITATIONS}.md`.
- Removed **24 Markdown files** (23 root-level internal reports plus `flutter/README.md`) and the whole `rc1_verification_logs/` directory (debug logs, exported sample PDFs/PNGs and screenshots).
- Retained all source code, required assets, runtime/native libraries, PDFium notices and licence files, database migration logic, tests, CI workflows and packaging scripts.
- Retained the root Python application and `tests/` as the **reference implementation and cross-runtime test target only**. It is not bundled in, imported by, or required by the Flutter application at runtime.
- Retained `flutter/tool/` verification utilities and the legacy `pdf_parity` tooling because packaging/verification scripts and maintainers still reference them; no dependency-bearing debug utility was deleted.
- Version audit completed: Flutter `3.0.0+2` (build 2), `AppConfig.appVersion` / Python `config.py` `3.0.0`, Windows/Inno metadata `3.0.0` (`3.0.0-rc1` installer filename), Linux package `3.0.0-rc1` / Debian `3.0.0~rc1`, Apple bundle versions from `pubspec.yaml`, workflow `APP_VERSION=3.0.0` / `RELEASE_VERSION=3.0.0-rc1`, and user/maintainer docs updated. Historical version references are preserved where they record history.
- Commit sequence on `release/2.0.0-rc1`: `fd825e6` (productization and cleanup), `66273f4` (updated settings goldens for the 3.0.0 label), `d1195a2`, `1f73267`, `5da950d` (packaging/CI fixes and reliable macOS runners), `bef543b` (include `.deb` in release assets and safely refresh candidate assets), followed by this report commit.

## 2. Removed and retained documentation

### Removed

Root-level obsolete/internal Markdown files removed:

`ANDROID_MANUAL_QA.md`, `AUDIT_REPORT.md`, `DEPENDENCY_AND_TECHNICAL_RISK_REPORT.md`, `FEATURE_INVENTORY.md`, `FLUTTER_MIGRATION_LOG.md`, `FLUTTER_MIGRATION_PLAN.md`, `M3_REPORT.md`, `M4_REPORT.md`, `M5_REPORT.md`, `M6_REPORT.md`, `M7_REPORT.md`, `M8_REPORT.md`, `M9_REPORT.md`, `M10_FINAL_REPORT.md`, `M10_RELEASE_NOTES.md`, `RC1_AUDIT_REPORT.md`, `RC1_FINAL_VERIFICATION_REPORT.md`, `RC1_FIX_REPORT.md`, `RC1_GITHUB_RELEASE_REPORT.md`, `REAL_PDF_PARITY_REPORT.md`, `RELEASE_BLOCKERS.md`, `RELEASE_QA_CHECKLIST.md`, `RESPONSIVE_UI_SPEC.md`, plus `flutter/README.md` and all of `rc1_verification_logs/` (build/test logs, screenshots and export samples).

These were internal milestone/audit/debug records, not user, contributor, legal or runtime-required documentation. Earlier history remains available in git history and in the immutable historical releases.

### Retained

- **User-facing:** `README.md`, `docs/INSTALL.md`, `docs/KNOWN_LIMITATIONS.md`, `CHANGELOG.md`, `LICENSE`.
- **Contributor/maintainer:** `docs/DEVELOPMENT.md`, `docs/RELEASE_CHECKLIST.md`.
- **Legal/third-party:** `flutter/THIRD_PARTY_NOTICES.md`, `flutter/third_party/pdfium/README.md`, `flutter/third_party/pdfium/licenses/libjpeg_turbo.md`, `flutter/assets/licenses/pdfium/libjpeg_turbo.md`, the bundled PDFium licence set (22 files checked by the verifier), and packaging licence copies.
- **Non-doc files that must stay:** app source, assets/fonts, native libraries, tests and fixtures, SQLite migrations, CI workflows, packaging scripts, Android/iOS project files; no user-data compatibility logic was changed or removed.

## 3. Installer formats produced

| Platform | Format | Filename | Signing state | User experience |
|---|---|---|---|---|
| Windows 10/11 x64 | Inno Setup `.exe` installer | `exam-trainer-3.0.0-rc1-windows-x64-setup.exe` | **Unsigned** (no Authenticode certificate) | Per-user default `%LOCALAPPDATA%\Programs\Exam Trainer`, Start Menu shortcut (optional Desktop shortcut), uninstaller. No `.bat` files required. Updates and uninstall preserve `%APPDATA%\ExamTrainer`. |
| Linux x64 | AppImage | `exam-trainer-3.0.0-rc1-linux-x86_64.AppImage` | Unsigned | Runs directly after `chmod +x`; needs FUSE or `--appimage-extract-and-run`. Bundles PDFium, SQLite, gate library, fonts, notices. |
| Linux x64 (Debian/Ubuntu) | `.deb` | `exam-trainer_3.0.0-rc1_amd64.deb` | Unsigned | `sudo apt install ./exam-trainer_3.0.0-rc1_amd64.deb`; installs `/opt/exam-trainer`, `/usr/bin/exam-trainer`, application-menu desktop entry and 512px icon. Declares GTK/X11 dependencies. Uninstall preserves user data. |
| macOS 12+ | `.dmg` | `exam-trainer-3.0.0-rc1-macos.dmg` | **Unsigned and not notarized** | Contains `Exam Trainer.app` and Applications shortcut; drag to Applications. |
| Android 7.0+ | Release APK | `exam-trainer-3.0.0-rc1-android.apk` | **Test-signed** with ephemeral CI key (`CN=Exam Trainer CI Test Key, O=Exam Trainer`); production signing configured via secrets is supported but not active | Not Android Debug-signed. Not store-ready as published. |
| iOS | Unsigned build archive | `exam-trainer-3.0.0-rc1-ios-unsigned.zip` | **Unsigned** | Not installable on a device; build artifact for signing preparation only. |
| All | Checksum manifest | `SHA256SUMS.txt` | n/a | Lists SHA-256 for all six release assets. |

macOS signing/notarization and iOS App Store/TestFlight requirements are documented in `docs/RELEASE_CHECKLIST.md`; no notarization or App Store readiness is claimed.

## 4. Platform build and runtime verification

Passing builds and packaging checks are separated below from full end-to-end GUI verification.

| Platform | Verified in CI / locally | Not verified in this phase |
|---|---|---|
| Cross-platform logic | `dart format` check, `flutter analyze`, **627 Flutter tests passed** (2 skipped private fixtures), **39 Python reference tests passed**. Public automated tests cover the six exam modes, PDF import/library flows with synthetic fixtures, autosave/resume, revision, results/history, exports, database migrations/backups and data compatibility. | Full manual clean-VM walkthrough of every workflow on every installed package; private real UNEC baseline and large 1500-question performance fixture were skipped as designed (not public). |
| Windows | Inno Setup compile; silent install; installed exe/native libraries/assets/notices; Start Menu shortcut created; reinstall/update with `%APPDATA%\ExamTrainer` marker preserved; uninstall removed app files and shortcut while preserving marker. | GUI launch on a clean Windows machine without Visual Studio/VC++ tools, interactive PDF file picker, full exam/export walkthrough, Authenticode signature/SmartScreen behavior. The installer does not bundle a separate VC++ redistributable. |
| Linux | AppImage and `.deb` built on Ubuntu 22.04; extraction/content checks; bundled PDFium, SQLite, gate and notices verified; `desktop-file-validate`; icon/desktop entry present; Xvfb first-launch smoke for **both `.deb` and AppImage** launched the app and created `data/ExamTrainer/exam_trainer.db`. Final released `.deb` downloaded, extracted and re-checked locally (packaging + notices PASS). | Full manual GUI walkthrough on a clean distro (PDF import, all six modes, results/export), Wayland/GPU and native file picker behavior; FUSE-based AppImage mount on a desktop (CI used extract-and-run where applicable). |
| macOS | DMG built; `hdiutil verify` VALID; DMG mounted read-only; `Exam Trainer.app` frameworks, native libraries, Applications shortcut and notices checked. | Launching the app on a real Mac, Gatekeeper acceptance, full GUI workflow. Build is unsigned and not notarized. |
| Android | Release APK built; native libraries/notices checked; `apksigner` confirms V2 signer certificate is the ephemeral test key, not Android Debug key. | Production-signed build (no repository secrets), installation/upgrade on a physical device, system file picker/share/save behavior. |
| iOS | Unsigned release build of `Runner.app` produced and zipped; frameworks and notices checked by packaging verifier. | Signing, archive export, TestFlight/App Store upload, installation and runtime on a device. |

Final release verification: all seven release files were downloaded from GitHub after the refresh, `sha256sum -c SHA256SUMS.txt` passed for all six packages, and release metadata (asset names, sizes, digests, checksum block in release notes) matches. See Section 7.

**Runtime verification caveat:** CI build/package tests and the Linux Xvfb/Windows install smokes do not constitute full runtime verification of all application features on clean virtual machines or physical devices. The six modes, autosave/recovery, results/history and export are covered by the automated Flutter test suite; a manual clean-machine walkthrough of PDF import through export remains an owner verification item before stable promotion.

## 5. Dependency bundling details

- **No Python, Flutter, Dart or pip packages are required by the installed application.** The Flutter app is AOT-compiled and has no Python subprocess or import dependency. The root Python reference implementation is not included in any installer.
- **PDFium:** bundled native library (`libpdfium.so` on Linux/Android; `pdfium.dll` on Windows; `PDFium.framework` on Apple), downloaded by the `pdfium_dart` build hook from the pinned `chromium/8125` source with checksum verification, then packaged into the app bundle.
- **PDFium gate:** `libpdfrx_pdfium_gate.so` / platform equivalent, built as a Dart native asset and bundled in `lib/` (Linux `.deb` inspection: `libpdfium.so` 8,049,768 bytes, `libsqlite3.so` 1,858,040 bytes, `libpdfrx_pdfium_gate.so` 17,096 bytes; AppImage and other platform bundles verified by the same packaging verifier).
- **SQLite:** `libsqlite3.so` / `sqlite3.dll` / sqlite framework built by the `sqlite3` Dart native-assets hook and bundled inside each platform bundle. The database file is created on first launch in the user's data directory.
- **Flutter runtime/assets:** engine libraries (`libflutter_linux_gtk.so`, `flutter_windows.dll`, Flutter/App frameworks on Apple platforms), `libapp.so`, fonts, UI assets, icons and licence notices are included in the bundle under `data/flutter_assets/` or platform equivalent.
- **Notices:** `THIRD_PARTY_NOTICES.md`, `LICENSE`, `PDFIUM_NOTICES.md` and the 22-file PDFium licence manifest are included and automatically checked for every package (repository + Linux + Windows + macOS + iOS/Android where applicable).
- **Linux system runtime:** GTK 3/X11/GL libraries are required from the host desktop; `.deb` declares them (`libc6 (>= 2.35)`, `libstdc++6`, `libgcc-s1`, `libgtk-3-0`, `libgl1`, `libx11-6`, `libxi6`, `libxfixes3`, `libxkbcommon0`, `libwayland-client0`, `libwayland-egl1`, `libepoxy0`, `libfontconfig1`, `libfreetype6`, `libpango-1.0-0`, `libcairo2`, `libgdk-pixbuf-2.0-0`, `libglib2.0-0`; recommends `xdg-utils`). The AppImage bundles the app and libraries and relies on the normal desktop stack.
- **Windows:** the Inno installer includes the app executable and bundled DLLs: `exam_trainer.exe`, `flutter_windows.dll`, `dartjni.dll`, `file_selector_windows_plugin.dll`, `pdfium.dll`, `pdfrx_pdfium_gate.dll`, `screen_retriever_windows_plugin.dll`, `sqlite3.dll` and `window_manager_plugin.dll`, plus assets, fonts, notices and licence files. **No separate Microsoft Visual C++ redistributable is bundled:** the CI runner has the Visual Studio runtime, but a clean Windows machine may require the compatible VC++ runtime from the OS or from owner-supplied installer packaging. This must be verified on a clean Windows VM (and the VC++ redistributable bundled if needed) before stable promotion; the unsigned installer has not been GUI-tested on a clean physical Windows desktop in this phase.
- **macOS/iOS:** Flutter and app frameworks plus PDFium/sqlite frameworks are embedded in the app bundle; Apple system frameworks are OS-provided.
- **Development/test-only (not shipped):** Flutter/Dart SDKs, `flutter_test`, `integration_test`, `flutter_lints`, `drift_dev`, `build_runner`, Python reference app, `requirements.txt` packages, CI tooling and test fixtures.

## 6. GitHub Actions results

Workflow: `.github/workflows/flutter.yml` (tests; builds for Linux, Windows, macOS, iOS, Android; packaging verification; prerelease publish/refresh). Historical `v2.0.0-rc1` release is never modified by this workflow.

| Run | Commit | Result | Notes |
|---|---|---|---|
| `52517950870` | pre-`66273f4` | Failed | Settings golden labels still expected the prior version; fixed in `66273f4`. |
| `52520808092` | `66273f4` | Failed | Windows script path and macOS artifact-verifier `--path` invocation; fixed in `d1195a2`. |
| `52522976223` | `d1195a2` | Cancelled | Inno Setup source-relative path issue fixed in `1f73267`; cancelled while Apple jobs were queued. |
| `52525268981` | `1f73267` | Cancelled (superseded) | Apple jobs queued on `macos-latest`; switched to `macos-15-intel` in `5da950d`. |
| `52529743369` | `5da950d` | **Success** | All jobs passed; published `v3.0.0-rc1` prerelease. Post-publish audit found `.deb` omitted from release globs/checksums and `SHA256SUMS.txt`. |
| `52534545742` | `bef543b` | **Success** | All 7 jobs passed: analyze/tests (627 Flutter passed, 2 skipped; 39 Python OK), build Android/Linux/iOS/macOS/Windows, and **publish or refresh v3.0.0-rc1**. Refreshed all six assets + `SHA256SUMS.txt` + release notes, including the `.deb` and corrected checksum block. |
| `52294000695` (historical) | `fe10037` | Success (earlier) | `v2.0.0-rc1`; untouched. |

Workflow fix in `bef543b`: release asset globs now include both `exam-trainer-*` and `exam-trainer_*.deb`; for an existing candidate prerelease the release job updates notes and uploads assets with `--clobber` only for `v${RELEASE_VERSION}` (`v3.0.0-rc1`). New versions still use a fresh `gh release create --prerelease --latest=false`. No stable release is created automatically.

CI evidence from final run `52534545742`:
- Flutter tests: `627 tests passed, 2 skipped.`
- Python reference tests: `Ran 39 tests ... OK`.
- Linux: AppImage and `.deb` built; artifact/notice verifiers PASS; `Launch smoke passed: database created at .../data/ExamTrainer/exam_trainer.db` for both packages; `Linux packages and launch smoke passed.`
- Windows: `Installer SHA-256: b801f798...`; Start Menu shortcut created; `Windows installer install, update, uninstall and user-data preservation checks passed.`
- macOS: `hdiutil: verify ... VALID`; artifact packaging and notices PASS; DMG built/verified.
- Android: V2 signer certificate `CN=Exam Trainer CI Test Key, O=Exam Trainer`; CI log explicitly marks it as an ephemeral test key, not production.
- iOS: `Packaged unsigned iOS build ...`; explicit warning: not App Store/TestFlight ready.
- Release job: `Release v3.0.0-rc1 already exists; refreshing its assets and notes from this verified run.` All assets uploaded and notes refreshed.

Note on tag vs. asset-build commit: release tag `v3.0.0-rc1` remains at `5da950d`; the refreshed assets were built by run `52534545742` at `bef543b`, which differs from the tag only in `.github/workflows/flutter.yml` (release glob/refresh logic). Application source is identical.

## 7. Artifact links and SHA-256 checksums

Release page: https://github.com/themusdi/ExamTrainerUNEC/releases/tag/v3.0.0-rc1

| Asset | Size (bytes) | SHA-256 |
|---|---:|---|
| [exam-trainer-3.0.0-rc1-android.apk](https://github.com/themusdi/ExamTrainerUNEC/releases/download/v3.0.0-rc1/exam-trainer-3.0.0-rc1-android.apk) | 86,018,161 | `d627c00e41d6e7468c216b377c96869b264dbf6c784d25333609e8807392dfa7` |
| [exam-trainer-3.0.0-rc1-ios-unsigned.zip](https://github.com/themusdi/ExamTrainerUNEC/releases/download/v3.0.0-rc1/exam-trainer-3.0.0-rc1-ios-unsigned.zip) | 14,899,180 | `f672377ede2f6aaa3aa9d2d10897bf5dc0f1f4c19dc07f785094119f9fa1ee7a` |
| [exam-trainer-3.0.0-rc1-linux-x86_64.AppImage](https://github.com/themusdi/ExamTrainerUNEC/releases/download/v3.0.0-rc1/exam-trainer-3.0.0-rc1-linux-x86_64.AppImage) | 18,490,560 | `33a5719b0c1fb7add749d0bd7992ccc5b5c7c7d8c59db4b3309c535207695015` |
| [exam-trainer-3.0.0-rc1-macos.dmg](https://github.com/themusdi/ExamTrainerUNEC/releases/download/v3.0.0-rc1/exam-trainer-3.0.0-rc1-macos.dmg) | 42,735,864 | `1e7f8d32c0f06ba3ca2530deaeda6b3c0d2501ccf6d30278028550cef55a0e62` |
| [exam-trainer-3.0.0-rc1-windows-x64-setup.exe](https://github.com/themusdi/ExamTrainerUNEC/releases/download/v3.0.0-rc1/exam-trainer-3.0.0-rc1-windows-x64-setup.exe) | 16,758,378 | `b801f79880ec3738cd67a8e21c7418cc20f0dccc0629eb4e69eb043c339d5a65` |
| [exam-trainer_3.0.0-rc1_amd64.deb](https://github.com/themusdi/ExamTrainerUNEC/releases/download/v3.0.0-rc1/exam-trainer_3.0.0-rc1_amd64.deb) | 15,016,466 | `849d5973372a6fc3e17e668c178102b63de7a047d531d4b0e9119053d99e26fb` |
| [SHA256SUMS.txt](https://github.com/themusdi/ExamTrainerUNEC/releases/download/v3.0.0-rc1/SHA256SUMS.txt) | 627 | `40e4b4e9c06c0194984dd27b8afdcdcfb2399aff3f3b7ed1f30fc25592153a10` |

Verification: the GitHub Release API reports exactly these seven assets with matching `sha256:` digests; all six packages were re-downloaded from the release and `sha256sum -c SHA256SUMS.txt` returned `OK` for each; `SHA256SUMS.txt` contains all six lines and the release body checksum block matches it. `v2.0.0-rc1` still has its original three assets, sizes and digests.

## 8. Remaining owner actions

1. **Android production signing:** add repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`; build and publish a production-signed APK/AAB (App Bundle for Play); install, upgrade and test on a physical device. The current test-signed APK cannot upgrade in place to a production-signed build and is not store-ready.
2. **Windows signing, VC++ runtime check and clean-machine check:** obtain an Authenticode code-signing certificate and sign the installer/executable; test on a clean Windows 10/11 machine that has no Flutter/Visual Studio/VC++ build tools, confirm whether the VC++ runtime is present or bundle the Microsoft Visual C++ redistributable in the installer if required; then manually test install, launch, PDF import, exam flows, export, update and uninstall.
3. **macOS signing and notarization:** sign with a Developer ID Application certificate and hardened runtime, notarize with `notarytool`, staple the ticket, and verify Gatekeeper acceptance and runtime on a clean Mac. The current DMG is unsigned and not notarized.
4. **iOS distribution:** provide Apple Developer team, distribution certificate, provisioning profile and App Store Connect record; produce a signed archive/IPA (`ExportOptions.plist.template` exists), upload to TestFlight/App Store Connect, and test on a physical device. The current zip is unsigned and not installable.
5. **Linux clean-distro verification:** manually test the released AppImage (including FUSE and `--appimage-extract-and-run`) and `.deb` via APT on clean Debian/Ubuntu systems, including menu launch, native file picker, Wayland/GPU, PDF import and exports.
6. **Real PDF corpus validation:** test additional permitted real UNEC question-bank PDFs; only one private baseline existed earlier and is not redistributed. Parser compatibility beyond synthetic fixtures is not proven for a wider corpus.
7. **Legal/licence review:** external review of third-party notices and store-compliance requirements is recommended before store distribution.
8. **Stable release promotion:** after the above, manually create stable `v3.0.0` (or publish `v3.0.0-rc2` first if fixes are needed), with release notes stating the actual signing state and verified checksums. Do not publish stable automatically. Historical `v2.0.0-rc1` must remain untouched.

## 9. Exact readiness status for stable v3.0.0

**Stable `v3.0.0` is NOT ready to publish.**

- **Ready for public testing as a prerelease (`v3.0.0-rc1`):**
  - Linux x64 AppImage and `.deb` build, pass content/notice/library checks, and pass an Xvfb first-launch database-creation smoke test. Clean-distro manual GUI testing remains recommended.
  - Windows x64 Inno Setup installer builds and passes silent install, update, Start Menu shortcut, uninstall and user-data-preservation smoke checks. It is **unsigned** and was not GUI-tested on a physical Windows desktop in this phase.
  - macOS DMG builds, verifies and mounts cleanly with all app frameworks/notices. It is **unsigned and not notarized** and was not launched on a real Mac.
- **Build artifact only, not distribution-ready:**
  - Android APK is release-built but **test-signed with an ephemeral CI key**; production signing secrets were not configured. No physical-device test.
  - iOS zip is an **unsigned release build artifact**, not installable on a device, not TestFlight/App Store ready.
- **Application behavior:** the automated public Flutter suite (627 passed, 2 private-fixture skips) covers the six exam modes, PDF library/import logic, revision, bookmarks/notes, history, statistics, exports, autosave/recovery and database migrations; Python reference tests (39) also pass. Full manual end-to-end verification of PDF import, all six modes, autosave recovery, results/history and export on each installed clean-machine package was **not** performed in this phase, so no claim is made that build/package tests prove full runtime behavior on every platform.

**Stable promotion blockers:** production signing for Android, Windows and Apple platforms; Windows clean-machine VC++ runtime verification (bundle the Microsoft VC++ redistributable if the clean machine lacks it); Apple notarization/Gatekeeper verification; iOS signed archive/TestFlight device test; physical-device Android install/upgrade test; clean-machine manual GUI validation on Windows/macOS/Linux; wider real UNEC PDF corpus validation; legal/licence review; explicit owner acceptance of remaining limitations. Until those are complete, `v3.0.0` remains an unpublished target and `v3.0.0-rc1` remains a prerelease.
