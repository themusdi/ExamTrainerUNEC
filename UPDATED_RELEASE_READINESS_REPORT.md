# Updated Release Readiness Report

Date: 2027-01-02 (final real-world validation and release preparation)
Branch: `feature/superwall-integration` (PR #5, open, not merged)
Validated code commit: `faa022834370e2967ea32b4d41ab00e2a17febaa` (CI run 46; green)
Stable release: **not published**. `v3.0.0-rc1` unchanged.

## Milestone result

| Area | Result |
|---|---|
| PR #4 and PR #5 | **Prepared, no conflicts, not merged.** Both are open and have no review approval yet. |
| Desktop clean-install smokes | **Passed on CI runners.** Linux system-wide `.deb` install and AppImage launch, Windows installed-app launch, and macOS copy-from-DMG launch are automated. |
| Android emulator | **Passed in CI.** Android 15 emulator runs the Home -> Settings integration workflow, then installs and launches the release APK and checks the resumed activity. |
| iOS simulator | **Passed in CI.** Xcode 26.3 with the matching iOS 26.2 simulator runtime builds, installs and launches the debug app through the Flutter test runner and runs the Home -> Settings integration workflow. |
| macOS Apple Silicon | **Implemented as a universal DMG.** Every Mach-O in the app is checked for both `x86_64` and `arm64`. |
| Logo | **Still blocked on the file.** The photo was supplied in chat again on 2027-01-02, but no logo file appeared in the workspace or repository; no artwork was recreated. |
| Security and signing | **All free preparation verified.** Workflow YAML, shell syntax, the 20 required secret names and the six `release` environment job references match the documentation. Credentials and environment protection remain owner actions. |
| Final regression | **Passed locally and in CI.** Python 63 tests, full Flutter 687 passed / 3 skipped, analyze/format clean, and all CI jobs in run 46 pass. |

## Repository and PR status

- **PR #4** (`production/security-readiness` -> `main`), head `d20f67d`, base `df61e815`, open,
  no reviews. Checks on `d20f67d` all succeeded (flutter run `52827334895`, security
  `52827334893`, cross-platform `52827334970`, codeql `52827334901`). `main` is an ancestor of
  the head.
- **PR #5** (`feature/superwall-integration` -> `production/security-readiness`), open, no
  reviews. Its base is PR #4's branch head `d20f67d`. PR #5 contains the Superwall integration
  and the validation/hardening work on top of the security/release changes (the Windows CI fix
  appears as an equivalent commit on each branch). PR #5 depends on PR #4's branch being merged
  to `main`; after that it can be retargeted to `main`.
- Local merge-tree checks (`git merge-tree --write-tree`) for `main` + PR #5 head and for PR #4
  head + PR #5 head both returned clean trees with **no conflicts**.
- Neither PR may be merged without the required review approval. No direct push to `main` was
  made, no release was created and `v3.0.0-rc1` was not touched.

## Validation matrix

| Platform | CI compile/package | Install and launch | Emulator/simulator workflow | Physical device / clean physical machine |
|---|---|---|---|---|
| Windows x64 | Build, artifact/PDFium notices, Inno Setup package | Silent install, reinstall/update, data preservation, installed `exam_trainer.exe` stayed running, uninstall | Not applicable | **Not done.** GitHub runner is not a clean end-user machine; manual GUI and VC++ runtime checks remain. |
| Linux x64 | Build, artifact/notices, package contents, desktop entry, AppImage tool hash | Extracted `.deb` and AppImage smoke; system-wide `apt-get install` of the `.deb` and `/usr/bin/exam-trainer` launch under Xvfb; AppImage runtime with `APPIMAGE_EXTRACT_AND_RUN=1` under Xvfb; package removal | Not applicable | **Not done.** Clean distribution, Wayland, GPU and native file-picker checks remain. |
| macOS universal | `flutter build macos --release`; every Mach-O has `x86_64` + `arm64`; DMG, frameworks and notices verified | DMG mounted, app copied to an Applications-style folder, installed executable stayed running | Not applicable | **Not done.** Manual Mac GUI walkthrough and signed/notarized run remain. |
| Android | `flutter build apk --release`, native libraries, notices, ephemeral test-key certificate check | Release APK installed on Android 15 emulator and launched; process alive and resumed activity; no `FATAL EXCEPTION` | Home -> Settings `integration_test` on the emulator | **Not done.** Physical install, file picker, save/share and upgrade remain. |
| iOS | `flutter build ios --release --no-codesign` and unsigned zip; simulator debug build through the Flutter test runner | Simulator debug app installed and launched by the Flutter test runner | Home -> Settings `integration_test` on the simulator | **Not done.** Physical device, TestFlight and App Store review remain. |

All desktop and mobile validation above runs on free GitHub-hosted runners. CI compilation
passed on the five platform builds; launch and workflow checks are separate steps. Emulator
and simulator results do not prove physical-device behavior. A standalone `simctl launch` of
the debug app on the simulator exits without a debugger/VM-service connection, so it is not
used as a pass criterion; the integration test is the simulator launch check.

## Final CI evidence (run 46)

Run: [flutter run 46](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/53272720937)
(`id 53272720937`), commit `faa0228`, conclusion **success**, 2027-01-02 08:32:25 UTC to
09:05:57 UTC. All eight jobs succeeded:

| Job | Job ID | Result |
|---|---|---|
| analyze, Flutter tests and Python reference tests | `164976941331` | success |
| iOS simulator install and workflow smoke | `164978407630` | success |
| build (android) | `164978407699` | success |
| build (linux) | `164978407716` | success |
| build (macos) | `164978407721` | success |
| build (windows) | `164978407724` | success |
| build (ios) | `164978407728` | success |
| Android emulator install and workflow smoke | `164982394606` | success |

iOS simulator job steps: simulator boot 08:39:25–08:46:19 (6 min 54 s), Flutter tool patch
08:46:19–08:49:28 (3 min 9 s), build/install/integration test 08:49:28–09:05:16
(15 min 48 s). No retry warning and no failure annotation occurred on this run.

Android emulator job: release APK install/launch smoke and Home -> Settings integration test
passed. Earlier failures and fixes:

- Android release APK crashed before Flutter started: under AGP 9, R8 removed the generated
  Room `WorkDatabase_Impl` no-argument constructor that WorkManager reflects on through
  AndroidX Startup (`NoSuchMethodException: androidx.work.impl.WorkDatabase_Impl.<init> []`).
  Fixed with keep rules for Room database and WorkManager `InputMerger` constructors in
  `android/app/proguard-rules.pro`, referenced by the release build type. The Android
  emulator job then passed in runs 39–42, 44 and 46.
- Run 43 failed with `Error: ADB exited with exit code 1` / `0 tests passed, 1 failed.` The
  Android script now force-stops the app, retries the integration test up to three times on a
  tool/ADB failure, and includes diagnostics and the last log lines in the failure annotation.
- The phone-width integration assertion was fixed to find the app name with `textContaining`
  against the welcome heading, because the phone app bar shows the destination label.

iOS simulator failures and fixes:

- Flutter 3.50.4 can miss the Dart VM Service line on the simulator log stream
  (flutter/flutter#181771), so the integration test hung after `Xcode build done`. The CI
  job applies the upstream flutter/flutter#193142 fix with
  `tool/patch_flutter_ios_log_stream.py` to the installed Flutter tool and rebuilds the tool
  snapshot. The patcher is idempotent, failed on an unexpected source layout, and was tested
  against the 3.50.4 `simulators.dart` source. The integration wrapper stops an attempt with
  no test output for three minutes after `Xcode build done`, reboots the simulator, and
  retries up to three times.
- Run 44 (Xcode 26.3 with the older iOS 18 runtime) had two hang warnings and then failed
  with `Unable to launch com.examtrainer.examtrainer ... FBSOpenApplicationServiceErrorDomain
  code 3 ... Unable to start the app on the device`.
- Run 45 (Xcode 16.4 with iOS 18.5 runtime) failed to resolve package dependencies:
  `superwall-ios >= 4.18.0` requires Swift tools 6.2, so Xcode 16 cannot build the app.
- Run 46 pinned Xcode 26.3 with its matching iOS 26.2 simulator runtime, kept the Flutter
  patch and retry logic, and passed on the first attempt.

## macOS universal build investigation

- The pinned `pdfium_dart` 0.4.5 package documents macOS `x64` and `ARM64` support and its build
  hook handles architecture-specific output. `pdfium_flutter` 0.4.4 embeds the PDFium
  XCFramework for macOS/iOS; its changelog includes a fix for macOS universal builds.
- Other macOS plugins are Flutter/Dart packages or `window_manager`, `file_selector_macos`,
  `url_launcher_macos` and `sqlite3` native assets; they do not pin Intel-only slices.
  `superwallkit_flutter` is iOS-only (not a macOS dependency).
- `tool/verify_macos_archs.sh` checks **every Mach-O** under `Contents/MacOS` and
  `Contents/Frameworks`, not only the main executable, for both slices.
- `packaging/macos/build_macos_dmg.sh` detects `universal`, `x64` or `arm64` from the main
  binary, verifies all Mach-O files and names the DMG `-macos-<arch>.dmg`. CI produced
  `exam-trainer-3.0.0-ci-macos-universal.dmg` and passed the copy-from-DMG launch smoke.
- The update checker accepts an explicit `universal` asset for macOS x64 and arm64 only and
  still rejects arch-neutral names. No stable or prerelease DMG was published in this task.

## Logo status

A logo image (navy tile, white graduation cap, white “E”, blue check mark) was attached in
chat again on 2026-12-31, 2027-01-01 and 2027-01-02. Searches of the workspace, home
directories, temp directories and repository found no image attachment or logo file; the
repository still has no `logo.png`, so the icons remain Flutter defaults and
`flutter/assets/branding/app_logo.png` is not enabled. `prepare_app_icons.py --verify` passes.
Required input: the original square PNG (preferably `logo.png`, 1024x1024 or larger, sRGB)
placed in the workspace or committed to the branch. Then run:

```sh
python flutter/tool/prepare_app_icons.py --source logo.png --apply --verify
```

## Security and signing preparation

- `release.yml` parses and references the `release` environment on all six build/sign/publish
  jobs (validate does not need secrets). Its 20 `secrets.*` names exactly match the 20 secret
  names documented in `docs/SIGNING.md`.
- Validation/PR workflows reference no signing secrets. Signing steps fail closed when a
  required secret is empty; temporary keychain/certificate files are removed in `always()`
  steps; the signed release cannot overwrite an existing release.
- Local checks passed earlier: all workflow YAML parses, all `flutter/**/*.sh` scripts pass
  `bash -n`, verification tools pass `py_compile`, and icon reference checks pass.
- Not available locally or anonymously: the protected environment configuration and actual
  credential values. No certificates or credentials were fabricated. The signed workflow has
  not run with real credentials.

## Final regression evidence

Local (final source state before the CI-only workflow changes):

- Python: **63 tests OK** (`python -m unittest discover -s tests -v`).
- Dart format: **clean**; `flutter analyze`: **No issues found**.
- Full Flutter suite: **687 passed, 3 skipped** (previous 686 plus the universal macOS update
  checker test).
- Targeted update checker: **27 tests passed**.
- Shell/YAML/Python syntax checks: passed.

CI: run 46 on commit `faa0228` passed all eight jobs listed above, including the full Flutter
and Python test job, all five platform builds, desktop clean-install/launch smokes, the
universal macOS check, the Android emulator release launch and integration test, and the iOS
simulator integration test.

## Remaining blockers before a stable release

1. **Logo file:** add the original artwork to the workspace/repository, then run the icon
   pipeline and enable the in-app logo asset.
2. **Review and merge:** PR #4 and PR #5 have no reviews yet. Obtain review approval; do not
   merge without it and do not push to `main`.
3. **Signed release:** configure the protected `release` environment and the 20 credentials;
   run the signed workflow only after explicit approval. The stable release remains unpublished.
4. **Physical devices and clean physical machines:** Android/iOS physical installation,
   file pickers, save/share and upgrades; manual clean-machine install and walkthrough for
   Windows, Linux and macOS; Windows VC++ runtime verification.
5. **Store distribution:** upload signed Android AAB and iOS IPA, complete metadata and review.
6. **Real PDF corpus:** validate with additional permitted real UNEC PDFs.
7. **Security/legal:** external legal review of notices for store distribution.
