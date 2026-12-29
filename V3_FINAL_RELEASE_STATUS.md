# Final Release Status — Exam Trainer 3.0.0

**Report date:** 2026-12-29
**Current release:** `v3.0.0-rc1` — prerelease only; **stable `v3.0.0` is not published**
**Release page:** https://github.com/themusdi/ExamTrainerUNEC/releases/tag/v3.0.0-rc1

---

## 1. Final main branch commit hash

- **Productization integration merge commit on `main`:** `e871350ada5eabe321cf3eba2d44c482e0c9e671` (pull request #1, merged 2026-12-29T14:45:18Z).
- This status file and the legacy macOS runner pin are added on top of that commit by pull request #2. Because a file cannot contain the hash of the commit that adds it, the immutable productization merge commit above is the verified code commit; the current `main` tip (the PR #2 merge commit) can be confirmed with `git rev-parse origin/main` or on the pull request page.

## 2. Pull request URL and merge confirmation

- **Productization pull request #1:** https://github.com/themusdi/ExamTrainerUNEC/pull/1
  - State: **closed / merged**; merged at `2026-12-29T14:45:18Z` with merge commit `e871350ada5eabe321cf3eba2d44c482e0c9e671`.
  - Method: normal merge commit (no force-push, no history rewrite).
  - Branch protection: `main` was not protected; no approval was required or bypassed.
- **Final report/CI maintenance pull request #2:** https://github.com/themusdi/ExamTrainerUNEC/pull/2
  - Adds `V3_FINAL_RELEASE_STATUS.md` and pins the legacy cross-platform macOS runner to `macos-15-intel` to avoid `macos-latest` queue cancellations. Merged into `main` through the normal GitHub merge process after its checks pass.
- Release branch `release/2.0.0-rc1` is kept (not deleted) so the historical workflow and release provenance remain available.

## 3. GitHub Actions run URL and results

### Pull request #1 verification

- **Flutter PR run** (`pull_request`, head `e8024a3`): https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52541748127 — **success**
  - `analyze, Flutter tests and Python reference tests`: success.
  - `build (linux)`, `build (windows)`, `build (macos)`, `build (ios)`, `build (android)`: all success.
  - `publish or refresh v3.0.0-rc1 GitHub prerelease`: skipped because releases only publish from `release/2.0.0-rc1` push.
- **Cross-platform PR run** (`pull_request`, head `e8024a3`): https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52541748240 — **success**
  - Tests and PyInstaller reference builds on Ubuntu, Windows and macOS with Python 3.12: all success.
  - Earlier attempts on the old matrix failed on Python 3.9 because current `reportlab` requires Python 3.10+ and GitHub's Ubuntu runner no longer provides 3.9; commit `e8024a3` aligned the legacy matrix with the documented Python 3.12 runtime. No test assertions were removed.

### `main` verification at merge commit `e871350`

- **Flutter pipeline on `main`** (`push`, head `e871350`): https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52544549557 — **success**
  - Analyze, Flutter tests and Python reference tests: success. Logs: **627 Flutter tests passed, 2 skipped** (private real-UNEC baseline and large performance fixture), **39 Python reference tests passed**.
  - `build (linux)`: success — AppImage and `.deb` built and verified; `Linux packages and launch smoke passed` (first-launch database creation for both packages).
  - `build (windows)`: success — Inno Setup installer built and verified; `Windows installer install, update, uninstall and user-data preservation checks passed.`
  - `build (macos)`: success — DMG verified and mounted; frameworks/notices checked; `Built and verified .../exam-trainer-3.0.0-rc1-macos.dmg`.
  - `build (android)`: success — APK built/checked; V2 signer is ephemeral `CN=Exam Trainer CI Test Key, O=Exam Trainer`, explicitly marked not production.
  - `build (ios)`: success — unsigned `Runner.app` packaged as `exam-trainer-3.0.0-rc1-ios-unsigned.zip`; explicitly marked not App Store/TestFlight ready.
  - `publish or refresh v3.0.0-rc1 GitHub prerelease`: **skipped by design** on `main` (condition requires push to `release/2.0.0-rc1`). This keeps `main` CI from modifying the published RC or creating stable releases. The RC1 release assets were verified separately.
- **Cross-platform reference pipeline on `main`** (`push`, head `e871350`): https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52544549554 — **success on attempt 2**
  - Attempt 1: Ubuntu and Windows tests passed; the macOS test job waited 15 minutes in the GitHub runner queue with no steps executed and was cancelled. This was a runner-capacity cancellation, not a test failure.
  - Attempt 2: all 6 jobs succeeded — tests and builds on Ubuntu, Windows and macOS with Python 3.12.
  - The workflow now pins its macOS jobs to `macos-15-intel`, matching the reliable Flutter workflow runner choice.
- **Docs/report pull request #2:** its PR checks and final `main` docs/CI push are workflow runs linked from https://github.com/themusdi/ExamTrainerUNEC/pull/2 and https://github.com/themusdi/ExamTrainerUNEC/actions. That change is report/CI-runner only and does not alter application code.

## 4. Current release URLs and asset verification

### `v3.0.0-rc1` (kept as prerelease)

- URL: https://github.com/themusdi/ExamTrainerUNEC/releases/tag/v3.0.0-rc1
- Release ID `502450679`; `prerelease: true`; `draft: false`; published `2026-12-29T13:43:58Z`; tag `v3.0.0-rc1` remains at `5da950d18cf561cdcff88530af1914d6220ee7cd` (the published assets were built by run `52534545742` at `bef543b`, a workflow-only follow-up to the tag commit).
- All seven files were downloaded again and checked: `sha256sum -c SHA256SUMS.txt` returned **OK for all six packages**.

| Asset | Size (bytes) | SHA-256 |
|---|---:|---|
| `exam-trainer-3.0.0-rc1-android.apk` | 86,018,161 | `d627c00e41d6e7468c216b377c96869b264dbf6c784d25333609e8807392dfa7` |
| `exam-trainer-3.0.0-rc1-ios-unsigned.zip` | 14,899,180 | `f672377ede2f6aaa3aa9d2d10897bf5dc0f1f4c19dc07f785094119f9fa1ee7a` |
| `exam-trainer-3.0.0-rc1-linux-x86_64.AppImage` | 18,490,560 | `33a5719b0c1fb7add749d0bd7992ccc5b5c7c7d8c59db4b3309c535207695015` |
| `exam-trainer-3.0.0-rc1-macos.dmg` | 42,735,864 | `1e7f8d32c0f06ba3ca2530deaeda6b3c0d2501ccf6d30278028550cef55a0e62` |
| `exam-trainer-3.0.0-rc1-windows-x64-setup.exe` | 16,758,378 | `b801f79880ec3738cd67a8e21c7418cc20f0dccc0629eb4e69eb043c339d5a65` |
| `exam-trainer_3.0.0-rc1_amd64.deb` | 15,016,466 | `849d5973372a6fc3e17e668c178102b63de7a047d531d4b0e9119053d99e26fb` |
| `SHA256SUMS.txt` | 627 | `40e4b4e9c06c0194984dd27b8afdcdcfb2399aff3f3b7ed1f30fc25592153a10` |

### Historical `v2.0.0-rc1` (unchanged)

- URL: https://github.com/themusdi/ExamTrainerUNEC/releases/tag/v2.0.0-rc1
- Release ID `500876143`; still prerelease; tag still at `fe100374506bcd29237d0f4492b4dd9338bf5a68`.
- Assets unchanged: `exam-trainer-android-2.0.0-rc1.apk` (86,018,161 bytes, `2f6d6886…`), `exam-trainer-linux-x64-2.0.0-rc1.tar.gz` (18,187,304 bytes, `746d1642…`), `SHA256SUMS.txt` (207 bytes, `ebb4d5d6…`).

### Releases list

- Only two prereleases exist: `v3.0.0-rc1` and `v2.0.0-rc1`. **No stable `v3.0.0` release exists.**

### README and install accuracy

- `README.md` is user-oriented, lists the actual RC1 filenames, describes installers/launchers per platform, data locations and platform limitations.
- `docs/INSTALL.md` instructions, verification commands, package names and update/uninstall behavior match the published assets.
- Legacy `build.bat`/`run.bat` files remain only for the Python reference implementation; users are not asked to run `.bat` files or use source folders to install the Flutter application.

## 5. Final repository cleanup summary

- `main` contains the completed productization work: Flutter 3.0.0 app, Windows/Linux/macOS/Android/iOS packaging, CI verification and prerelease workflow, user docs and legal notices.
- Current `main` tree audit:
  - **No private UNEC PDFs or confidential exam data.** `example/UNEC__1766473181.pdf` (9,234,236 bytes) existed on old `main` and is removed from the current tree by the merge. The only remaining tracked PDFs are **21 synthetic test fixtures** (about 406 KB total) under `flutter/test/fixtures/pdf/`.
  - **History note:** the old `example/UNEC__1766473181.pdf` blob still exists in earlier `main` commits (`7a206ed` / `caa0c6e`). Removing it from history requires a history rewrite or GitHub support request; force-push/history rewrite was not performed. If that file is confidential, the owner should request a history purge through GitHub support.
  - **No signing keys, keystores, certificates, passwords or committed secrets.** CI reads optional Android signing secrets and generates an ephemeral test key in the runner temp folder only when they are absent. No keystore/key.properties is tracked.
  - **No tracked build output, local debug files, logs, screenshots or temporary artifacts.** Local ignored QA folders/files in the development workspace are not tracked and are not on `main`.
  - Required app source, assets/fonts, runtime libraries, PDFium notices, third-party licences, tests, migrations, packaging scripts and CI workflows are present.
  - Product version is consistently **3.0.0** (`pubspec.yaml` `3.0.0+2`, `AppConfig.appVersion`, `config.py`, Windows/Linux/macOS metadata, workflow `APP_VERSION=3.0.0`, `RELEASE_VERSION=3.0.0-rc1`). Remaining `2.0.0` strings are historical changelog/release references and the historical release branch name.
- Cleanup retained from the productization phase: removed 24 internal Markdown files (M0–M10/migration/RC1/audit reports plus `flutter/README.md`) and all of `rc1_verification_logs/` (build/test logs, screenshots, export samples). Retained README, CHANGELOG, LICENSE, `docs/{INSTALL,DEVELOPMENT,RELEASE_CHECKLIST,KNOWN_LIMITATIONS}.md`, third-party/PDFium notices, source, tests and CI.
- Final report renamed from `V2_FINAL_PRODUCTIZATION_REPORT.md` to `V3_FINAL_PRODUCTIZATION_REPORT.md`; this file is `V3_FINAL_RELEASE_STATUS.md`.
- The legacy cross-platform workflow was aligned to the documented Python 3.12 test runtime (`reportlab` requires Python 3.10+, and the Ubuntu runner no longer offers 3.9) and its macOS jobs now use `macos-15-intel`.

## 6. Remaining signing and runtime limitations

- **Windows:** installer is unsigned (no Authenticode certificate), so SmartScreen may warn. The installer does **not** bundle a separate Microsoft Visual C++ redistributable; a clean Windows machine without Visual Studio/VC++ tools could lack the runtime. GUI launch, PDF import, six exam modes, autosave/recovery, results/history, export and interactive uninstall/update were not manually walked through on a clean physical Windows desktop. CI only proves build, silent install/update/uninstall, shortcut and user-data-preservation smoke checks.
- **macOS:** DMG/app are unsigned and not notarized. No clean-Mac launch, Gatekeeper acceptance or GUI walkthrough was performed. Developer ID signing, hardened runtime, notarization and stapling remain owner actions.
- **Android:** published APK is signed with an ephemeral CI test key (`CN=Exam Trainer CI Test Key, O=Exam Trainer`), not a production key. No production signing secrets are configured. No physical-device install, upgrade, file picker, export/share or lifecycle test was performed. A test-signed APK cannot upgrade in place to a production-signed build.
- **iOS:** only an unsigned build zip is attached; it is not installable and not TestFlight/App Store ready. Apple certificates, provisioning, signed archive/IPA, App Store Connect upload and device testing remain owner actions.
- **Linux:** CI verifies AppImage/`.deb` contents, desktop entry/icon, bundled libraries/notices and Xvfb first-launch database creation. Clean-distro manual GUI testing (PDF import, all six modes, exports, native file picker, Wayland/GPU, FUSE) and older-glibc distributions were not verified; the packages use a glibc 2.35 baseline.
- **Runtime coverage:** the 627 passing Flutter tests cover the six exam modes, PDF parsing/import logic, revision, bookmarks/notes, history, statistics, exports, autosave/resume and database migrations, but **a successful build or automated test is not proof of real-device or clean-machine runtime behavior**. Full manual clean-machine walkthroughs of PDF import through export remain incomplete.
- **PDF corpus:** only one earlier private real UNEC PDF baseline existed and is not redistributed. The wider real-world UNEC PDF corpus has not been validated; public tests use synthetic fixtures.
- **Legal/compliance:** notices are bundled and checked automatically; external legal review for store distribution and third-party licences is still recommended.
- **Signing credentials:** none are present, and no production keys were generated or committed during this work.

## 7. Exact requirements for stable `v3.0.0`

Do not publish stable `v3.0.0` until all of the following are completed or explicitly accepted and authorized by the owner:

1. **Windows**
   - Obtain an Authenticode code-signing certificate and sign the installer and executable.
   - Test on a clean Windows 10/11 machine without Visual Studio, Flutter or VC++ build tools.
   - Confirm the Microsoft Visual C++ runtime is present; if not, bundle the Microsoft VC++ redistributable in the installer and re-verify.
   - Manually test install, first launch, PDF import, all six exam modes, autosave/recovery, results/history, exports, update and uninstall, confirming `%APPDATA%\ExamTrainer` is preserved unless explicitly removed.
2. **macOS**
   - Sign `Exam Trainer.app` with a Developer ID Application certificate, hardened runtime and entitlements; sign the DMG.
   - Notarize with Apple `notarytool`, staple the ticket, and verify Gatekeeper acceptance and full runtime behavior on a clean Mac.
   - Manually test install, first launch, PDF import, six modes, autosave/recovery, results/history, exports and data preservation.
3. **Android**
   - Create/upload a production keystore outside the repository and configure repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.
   - Build a production-signed APK and an Android App Bundle (`.aab`) as required by the store; verify the signing certificate is the production key.
   - Install, upgrade, exercise PDF import/file picker/exports and confirm data preservation on a physical Android device.
4. **iOS**
   - Provide Apple Developer team ID, distribution certificate and provisioning profile in private storage/CI secrets.
   - Produce a signed archive/IPA, upload to App Store Connect/TestFlight, and test on a physical iOS device (including PDF import, file picker, export and data preservation).
5. **Linux**
   - Manually verify the released AppImage (including FUSE and `--appimage-extract-and-run`) and `.deb` via APT on clean Debian/Ubuntu systems, including menu launch, native file picker, Wayland/GPU, all six modes and exports.
6. **Application runtime verification**
   - Complete a manual clean-machine walkthrough on every supported platform for PDF import, all six exam modes, autosave and recovery, results/history, exports, update behavior, and uninstall with user-data preservation.
7. **PDF compatibility**
   - Test additional permitted real UNEC question-bank PDFs and resolve any parser/layout issues; confirm no confidential exam data is committed or redistributed.
8. **Legal and repository hygiene**
   - Complete any required external licence/store-compliance review.
   - Decide whether the old `example/UNEC__1766473181.pdf` blob in prior `main` history must be purged via GitHub support/history rewrite; current `main` tree does not contain it.
   - Re-run the full CI pipeline on the final release commit and confirm all assets match `SHA256SUMS.txt`.
9. **Publication decision**
   - Obtain explicit owner authorization to publish stable `v3.0.0` (or publish `v3.0.0-rc2` first if fixes are needed).
   - Do not publish stable automatically. Do not modify or overwrite historical `v2.0.0-rc1` or the existing `v3.0.0-rc1` tag/assets without explicit authorization.
