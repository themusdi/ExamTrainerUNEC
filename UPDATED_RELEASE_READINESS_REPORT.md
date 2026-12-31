# Updated Release Readiness Report

Date: 2026-12-31 (validation and hardening follow-up)
Branch: `feature/superwall-integration` (PR #5, open, not merged)
Stable release: **not published**. `v3.0.0-rc1` unchanged.

## Milestone result

| Area | Result |
|---|---|
| PDF backward compatibility | **Verified.** Every historical fixture with a usable answer key and the private 166-page real PDF produce identical results. Legacy `•`-only PDFs without `√` are intentionally rejected with a specific error instead of importing an empty answer key. New legacy regression fixtures and Python/Dart parity tests added. |
| Update checker hardening | **Implemented and verified locally.** Strict SemVer 2.0.0, strict desktop architecture matching, Apple Silicon vs Intel, Linux x64 vs arm64, Android fat APK, iOS release-page-only, bounded streaming fetch, primary/secondary rate limits, HTTPS filtering, non-blocking checks and local HTTP tests. |
| Release asset consistency | **Fixed.** macOS release asset is now `exam-trainer-<version>-macos-x64.dmg`; the release job checks the binary has `x86_64`. Windows, Linux, Android and iOS asset names match the update checker's rules. No release was published. |
| Product quality audit follow-up | **Updated.** High-priority update-checker findings fixed; remaining items documented. Logo remains blocked on the file. |
| Logo integration | **Blocked on the logo file.** A logo image was visible in chat, but its bytes were not accessible in the workspace. Existing icons remain Flutter defaults; nothing was fabricated. |

## What changed in this validation milestone

- Specific legacy bullet-only error (`pdf_format.py`, `pdf_parser.py`, Dart mirrors).
- Legacy fixtures `legacy_fonts_spacing`, `legacy_marker_positions`, `legacy_multipage`
  and negative fixture `legacy_bullets_without_correct`, with Python references and generator
  `flutter/tool/pdf_parity/make_legacy_fixtures.py`.
- Update checker hardening in `flutter/lib/services/update_service.dart` and expanded tests.
- macOS DMG naming in `flutter/packaging/macos/build_macos_dmg.sh` and
  `.github/workflows/release.yml`, including an `x86_64` binary check.
- README, CHANGELOG, SECURITY-related, RELEASE, SIGNING, KNOWN_LIMITATIONS and the six
  milestone reports updated.

## Verification evidence (local, this milestone)

- Python suite: **63 tests OK** (`python -m unittest discover -s tests -v`).
- Dart formatting check: **clean** (`dart format --output=none --set-exit-if-changed lib
  test integration_test tool`).
- `flutter analyze`: **No issues found**.
- Full Flutter suite: **686 passed, 3 skipped** (Linux local run, Flutter 3.50.4 / Dart
  3.14.4). The private real-PDF baseline ran and passed in this workspace.
- Targeted PDF parity: historical fixtures, real 166-page baseline (700 questions, 5555
  items) and new legacy fixtures pass.
- Update checker tests: 26 unit/HTTP tests + Settings widget test.
- PDF format tests: 22 Python tests, 16 Dart unit tests, 10 Dart fixture parity tests,
  plus the historical legacy parity test in `pdf_parity_test.dart`.
- Shell syntax check: `bash -n packaging/macos/build_macos_dmg.sh` passed.
- Workflow YAML parses for `release.yml`, `flutter.yml`, `main.yml`.
- CI on the pushed commit runs all relevant workflows and the five platform builds; results
  are visible on PR #5.

## Remaining blockers before a stable release

1. **Logo file:** provide the original logo as a file in the workspace or commit it, then run
   `python flutter/tool/prepare_app_icons.py --source <file> --apply --verify` and enable
   the in-app asset.
2. **Review/merge:** PR #4 and PR #5 still need review and merge; no direct push to `main`.
3. **Signed release:** configure the protected `release` environment and Windows, Apple,
   Android and GPG credentials; run the signed workflow only after explicit approval.
4. **Real devices and clean machines:** Android/iOS physical installation and upgrade,
   clean-machine installs on Windows/Linux/macOS, file pickers, share/save and GPU/Wayland
   checks.
5. **Store distribution:** upload signed Android AAB and iOS IPA, complete store metadata.
6. **Real PDF corpus:** validate with additional permitted real UNEC PDFs, including any
   highlight-only or merged-column layouts (these fail with a clear error rather than being
   guessed).
7. **macOS architecture:** the published DMG is Intel x64 only. Publish an arm64 or universal
   DMG with a matching architecture token before Apple Silicon gets a direct download
   (currently it gets the release page). Linux arm64 also gets the release page.
8. **Security/legal:** external legal review of notices for store distribution.
