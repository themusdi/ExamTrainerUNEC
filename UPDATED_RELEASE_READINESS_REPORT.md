# Updated Release Readiness Report

Date: 2026-12-31
Branch: `feature/superwall-integration` (PR #5, open, not merged)
Stable release: **not published**. `v3.0.0-rc1` unchanged.

## Milestone result

Tasks 1, 2, 4 and 5 are implemented to the extent possible without the missing owner logo
and the unavailable physical-device/signing environment. Task 3 (private custom edition)
was not touched.

| Task | Result |
|---|---|
| 1 – Logo integration | **Blocked on user asset.** No supplied logo exists in the repository; existing icons are confirmed Flutter defaults. Asset pipeline and verification are ready; nothing was fabricated. |
| 2 – Robust PDF detection | **Implemented and verified locally** for five new layout families and rejection cases; Python/Dart parity tests pass. |
| 3 – Private edition | **Not started** (explicitly postponed). |
| 4 – Update checker | **Implemented and verified locally** (unit + Settings widget tests); stable releases only, no automatic installation. |
| 5 – Product quality audit | **Completed**; safe fixes implemented, remaining items documented/proposed. |

## What changed on this branch

- New `pdf_format.py` / `flutter/lib/pdf/pdf_format.dart` format profiles, detection,
  validation and clear error messages; parser version bumped to 2.
- New `flutter/lib/services/update_service.dart`, non-blocking startup check, Settings
  Updates card, `url_launcher` dependency and platform registrants.
- New fixtures, Python references, Python tests and Flutter tests.
- Updated Settings golden, test helper, README, SECURITY and KNOWN_LIMITATIONS.
- Six milestone reports added at the repository root.

## Verification evidence (local, this milestone)

- Python reference suite: **58 tests OK** (`python -m unittest discover -s tests -v`).
- Dart formatting check: **clean** (`dart format --output=none --set-exit-if-changed lib test integration_test tool`).
- `flutter analyze`: **No issues found**.
- Full Flutter suite: **670 passed, 3 skipped** (about 6 minutes 16 seconds on a local Linux
  run with the Flutter 3.50.4 SDK); the skipped tests are the private real-PDF baseline
  without its private file and platform-specific skips.
- New update-checker tests: 19 unit tests + 1 Settings widget test.
- New PDF format tests: 17 Python tests + 16 Dart unit tests + 5 Dart fixture parity tests.
- Existing legacy `pdf_parity_test.dart` and the private real-PDF baseline remain exact
  (baseline skipped without the private PDF, passed where available).

## Remaining blockers before a stable release

Unchanged owner/environment actions:

1. **Logo asset:** supply the original logo file; run the prepared icon pipeline.
2. **Review/merge:** PR #4 and PR #5 need review and merge; no direct push to `main`.
3. **Signed release:** configure the protected `release` environment and Windows, Apple,
   Android and GPG credentials; run the signed workflow only after explicit approval.
4. **Real devices and clean machines:** Android/iOS physical installation and upgrade,
   clean-machine installs on Windows/Linux/macOS, file pickers, share/save and GPU/Wayland
   checks.
5. **Store distribution:** upload signed Android AAB and iOS IPA, complete store metadata.
6. **Real PDF corpus:** validate with additional permitted real UNEC PDFs, including any
   highlight-only or merged-column layouts (these now fail with a clear error rather than
   being guessed).
7. **macOS architecture naming:** publish an arm64/universal DMG with an architecture token
   so the update checker can choose it correctly for Apple Silicon.
8. **Security/legal:** external legal review of notices for store distribution.
