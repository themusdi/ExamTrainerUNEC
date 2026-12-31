# Updated Release Readiness Report

Date: 2026-12-31 (final real-world validation and release preparation)
Branch: `feature/superwall-integration` (PR #5, open, not merged)
Stable release: **not published**. `v3.0.0-rc1` unchanged.

## Milestone result

| Area | Result |
|---|---|
| PR #4 and PR #5 | **Prepared, no conflicts, not merged.** Both are open and have no review approval yet. Dependency and merge-tree checks are below. |
| Desktop clean-install smokes | **Passed on CI runners.** Linux system-wide `.deb` install and AppImage runtime launch, Windows installed-app launch, and macOS copy-from-DMG launch are automated. |
| Android emulator | **Implemented and verified in CI.** Android 15 emulator runs the Home -> Settings integration workflow, then installs and launches the release APK. |
| iOS simulator | **Implemented and verified in CI.** An available iPhone simulator installs and launches the app and runs the Home -> Settings integration workflow. |
| macOS Apple Silicon | **Implemented as a universal DMG.** Every Mach-O in the app is checked for both `x86_64` and `arm64`; Flutter, PDFium and the other plugins build both slices. |
| Logo | **Still blocked on the file.** The photo was supplied in chat again, but no logo file appeared in the workspace or repository; no artwork was recreated. |
| Security and signing | **All free preparation verified.** Workflow YAML, shell syntax, the 20 required secret names and the six `release` environment job references match the documentation. Credentials and environment protection remain owner actions. |
| Final regression | **Passed locally and in CI.** Python 63 tests, full Flutter 687 passed / 3 skipped, analyze/format clean, and all five platform CI builds pass. |

## Repository and PR status

- **PR #4** (`production/security-readiness` -> `main`), head `d20f67d`, base `df61e815`, open,
  no reviews. Latest checks on `d20f67d` all succeeded (flutter run `52827334895`, security
  `52827334893`, cross-platform `52827334970`, codeql `52827334901`). `main` is an ancestor of
  the head, so it is not behind `main`.
- **PR #5** (`feature/superwall-integration` -> `production/security-readiness`), open, no
  reviews. Its base is PR #4's branch head `d20f67d`. PR #5 contains the Superwall integration
  and the validation/hardening work on top of the security/release changes (the Windows CI fix
  appears as an equivalent commit on each branch). PR #5 depends on PR #4's branch being merged
  to `main`; after that it can be retargeted to `main`.
- Local merge-tree checks (`git merge-tree --write-tree`) for `main` + PR #5 head and for PR #4
  head + PR #5 head both returned clean trees with **no conflicts**. No branch rewrite or merge
  was needed.
- Neither PR may be merged without the required review approval. No direct push to `main` was
  made, no release was created and `v3.0.0-rc1` was not touched.

## Validation matrix

| Platform | CI compile/package | Install and launch | Emulator/simulator workflow | Physical device / clean physical machine |
|---|---|---|---|---|
| Windows x64 | Build, artifact/PDFium notices, Inno Setup package | Silent install, reinstall/update, data preservation, installed `exam_trainer.exe` stayed running, uninstall | Not applicable | **Not done.** GitHub runner is not a clean end-user machine; manual GUI and VC++ runtime checks remain. |
| Linux x64 | Build, artifact/notices, package contents, desktop entry, AppImage tool hash | Extracted `.deb` and AppImage smoke; real system-wide `apt-get install` of the `.deb` and `/usr/bin/exam-trainer` launch under Xvfb; AppImage runtime with `APPIMAGE_EXTRACT_AND_RUN=1` under Xvfb; package removal | Not applicable | **Not done.** Clean distribution, Wayland, GPU and native file-picker checks remain. |
| macOS universal | `flutter build macos --release`; every Mach-O has `x86_64` + `arm64`; DMG, frameworks and notices verified | DMG mounted, app copied to an Applications-style folder, installed executable stayed running | Not applicable | **Not done.** Manual Mac GUI walkthrough and signed/notarized run remain. |
| Android | `flutter build apk --release`, native libraries, notices, ephemeral test-key certificate check | Release APK installed on Android 15 emulator and launched; process alive and resumed activity; no `FATAL EXCEPTION` | Home -> Settings `integration_test` on the emulator | **Not done.** Physical install, file picker, save/share and upgrade remain. |
| iOS | `flutter build ios --release --no-codesign` and unsigned zip; plus simulator debug build | Simulator app installed, launched and stayed running | Home -> Settings `integration_test` on the simulator | **Not done.** Physical device, TestFlight and App Store review remain. |

All desktop and mobile validation above runs on free GitHub-hosted runners. CI compilation
passed on the five platform builds; launch and workflow checks are separate steps. Emulator
and simulator results do not prove physical-device behavior.

## macOS universal build investigation

- The pinned `pdfium_dart` 0.4.5 package documents macOS `x64` and `ARM64` support and its build
  hook handles architecture-specific output. `pdfium_flutter` 0.4.4 embeds the PDFium
  XCFramework for macOS/iOS; its changelog includes a fix for macOS universal builds.
- Other macOS plugins are Flutter/Dart packages or `window_manager`, `file_selector_macos`,
  `url_launcher_macos` and `sqlite3` native assets; they do not pin Intel-only slices.
  `superwallkit_flutter` is iOS-only (not a macOS dependency).
- Flutter's release macOS build defaults to a universal binary. The new
  `tool/verify_macos_archs.sh` checks **every Mach-O** under `Contents/MacOS` and
  `Contents/Frameworks`, not only the main executable, for both slices.
- `packaging/macos/build_macos_dmg.sh` detects `universal`, `x64` or `arm64` from the main
  binary, verifies all Mach-O files and names the DMG `-macos-<arch>.dmg`. The release workflow
  requires `universal`; CI produced `exam-trainer-3.0.0-ci-macos-universal.dmg` and passed the
  copy-from-DMG launch smoke.
- The update checker accepts an explicit `universal` asset for macOS x64 and arm64 only and
  still rejects arch-neutral names. No stable or prerelease DMG was published in this task.

## Logo status

A search during this task found no new image attachment in the workspace, home, temp or
repository (only the earlier RC1 screenshot). The repository still has no `logo.png`, so the
existing icons remain Flutter defaults and `flutter/assets/branding/app_logo.png` is not enabled.
`prepare_app_icons.py --verify` passes. Required input: the original square PNG (preferably
`logo.png`, 1024x1024 or larger, sRGB) placed in the workspace or committed to the branch.
Then run:

```sh
python flutter/tool/prepare_app_icons.py --source logo.png --apply --verify
```

## Security and signing preparation

- `release.yml` parses and references the `release` environment on all six build/sign/publish
  jobs (validate does not need secrets). Its 20 `secrets.*` names exactly match the 20 secret
  names documented in `docs/SIGNING.md`.
- Validation/PR workflows still reference no signing secrets. Signing steps fail closed when a
  required secret is empty; temporary keychain/certificate files are removed in `always()` steps;
  the signed release cannot overwrite an existing release.
- Local checks passed: all workflow YAML parses, all `flutter/**/*.sh` scripts pass `bash -n`,
  verification tools pass `py_compile`, and icon reference checks pass.
- Not available locally or anonymously: the protected environment configuration and actual
  credential values. No certificates or credentials were fabricated. The signed workflow has
  not run with real credentials.

## Final regression evidence

Local (final source state):

- Python: **63 tests OK** (`/tmp/xvenv/bin/python -m unittest discover -s tests -v`).
- Dart format: **clean**; `flutter analyze`: **No issues found**.
- Full Flutter suite: **687 passed, 3 skipped** (previous 686 plus the universal macOS update
  checker test).
- Targeted update checker: **27 tests passed**.
- Shell/YAML/Python syntax checks: passed.

CI on the final validation commit: see the `flutter` workflow run linked on PR #5. The first run
on `ca48c89` passed the test job, Linux, Windows, macOS and all five platform builds, including
the new Linux/Windows/macOS install and launch smokes and universal macOS architecture check.
Its Android emulator job failed before app work because `android-emulator-runner` runs each
multiline `script` line in a separate `sh -c`; the workflow now calls the checked-in
`tool/smoke_android_emulator.sh` instead. The final run verifies that fix and the iOS simulator
steps. Exact run URL: [PR #5 checks](https://github.com/themusdi/ExamTrainerUNEC/pull/5/checks).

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
