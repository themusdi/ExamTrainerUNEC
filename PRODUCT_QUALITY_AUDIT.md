# Product Quality Audit

Date: 2026-12-31 (final validation follow-up)
Scope: Flutter app (Windows, Linux, macOS, Android, iOS), Python reference parser and
shipping configuration.

## Critical

No new critical defects were found. Existing security controls (parameterised SQLite access,
path sanitisation, CSV injection protection, signing/secrets separation, HTTPS release
workflow) remain in place.

## High

| ID | Finding | Status |
|---|---|---|
| H1 | PDF parsing recognised only `•`/`√`; other marker systems were rejected or, for `•`-only files, imported with an all-wrong key. | **Fixed** with evidence-based profiles and strict validation. Bullet-only legacy files now fail with a specific error. See `PDF_FORMAT_COMPATIBILITY_REPORT.md`. |
| H2 | There was no in-app way to discover newer stable releases or a safe platform download link. | **Implemented** in the update checker (Settings card, background check, platform asset selection, no automatic install). |
| H3 | Parser errors were generic for recognisable but unsupported layouts. | **Fixed**: actionable errors list supported markers, name the failing question, and state when colour/highlight-only PDFs cannot be read. |
| H4 | Update-checker edge cases: loose SemVer parsing, `x86_64` matching `x86`, arch-neutral desktop files treated as compatible, response cap checked only after full read, secondary rate limits not classified, non-HTTPS release/asset URLs accepted, macOS DMG had no architecture token. | **Fixed** in the validation milestones: strict SemVer 2.0.0, token-aware architecture matching, strict desktop arch match, streaming byte cap, primary/secondary rate-limit detection, HTTPS filtering, and a universal macOS DMG whose every Mach-O must contain `x86_64` and `arm64`; an explicit `universal` token is accepted for those two architectures only. |
| H5 | Android release APK crashed before Flutter started: under AGP 9, R8 removed the generated `WorkDatabase_Impl` no-argument constructor that WorkManager reflects on through AndroidX Startup (`NoSuchMethodException`). Debug builds were unaffected. | **Fixed** with keep rules for Room database and WorkManager `InputMerger` constructors in `android/app/proguard-rules.pro`, referenced by the release build type. The Android 15 emulator job now installs and launches the release APK, confirms the resumed activity, and passes the Home -> Settings integration workflow. |

## Medium

| ID | Finding | Status |
|---|---|---|
| M1 | A PDF with options but no correct marker could be imported silently. | **Fixed**: rejected for legacy and new profiles; the legacy error is specific; no cache entry is written. |
| M2 | A startup update check must not delay startup or break offline use. | **Fixed**: runs after `runApp` with `unawaited`, 8-second timeout, errors contained, 24-hour interval; damaged stored interval values cannot block a check. |
| M3 | Offering a wrong-architecture installer is worse than offering none. | **Fixed**: strict desktop architecture matching; Apple Silicon selects the verified universal macOS DMG when published; ARM Linux gets the release page. |
| M4 | iOS users cannot install an IPA directly; suggesting one would be misleading. | **Fixed**: iOS never receives an IPA link and shows App Store/TestFlight guidance. |
| M5 | All platform icons are still the default Flutter icon; the owner-supplied logo is not available as a file. | **Blocked on user asset.** A logo image was shown in chat, but its bytes were not accessible in the workspace. Pipeline, validation and build-reference checks are ready (`LOGO_INTEGRATION_REPORT.md`). Nothing was fabricated. |
| M6 | Cache invalidation when parser behaviour changes. | **Fixed**: `PARSER_VERSION` bumped to 2 in Python and Dart; old caches are ignored. |
| M7 | Settings golden image changed because the Updates card is new. | **Fixed**: golden regenerated; related widget and responsive tests pass. |
| M8 | macOS release asset could not be distinguished by architecture. | **Fixed**: release asset is `exam-trainer-<version>-macos-universal.dmg`; build packaging and release CI verify `x86_64` and `arm64` in every Mach-O; update checker offers it to both architectures only. |

## Low

| ID | Finding | Status |
|---|---|---|
| L1 | The in-app empty-state/help text still describes only the original `•`/`√` layout. | **Open (documented)**. Error messages and README describe the full supported set. Changing parity-tested help text requires updating both references. |
| L2 | Update availability is shown only in Settings, not as a global banner or notification. | **Proposed** (new UI behaviour; needs approval). |
| L3 | There is no one-click diagnostics/log export. | **Proposed** (new feature; needs approval). |
| L4 | Android uses legacy launcher mipmaps, not an adaptive icon. | **Deferred** until the logo file is applied. |
| L5 | `two_columns.pdf` legacy parity keeps the original parser's left-column-only thresholds; right-column options beyond `x0=45` are ignored. | **Documented**, not changed: a legacy-layout compatibility rule. Use the new column profile for clearly separated columns. |
| L6 | Physical-device, clean-machine, real-device upgrade and wider real-PDF checks remain incomplete. | **Partly addressed in CI**: Linux system-wide `.deb` install, AppImage runtime launch, Windows installed-app launch, macOS copy-from-DMG launch, Android emulator workflows and iOS simulator workflows are automated. Physical devices, real clean machines, upgrades and wider real-PDF checks remain owner/environment actions. |
| L7 | No arm64/universal macOS build is published. | **Implemented in the build/CI**: the DMG is now universal (`x86_64` + `arm64`) and every Mach-O slice is verified. No stable release is published yet; the signed release workflow must run with owner credentials before Apple Silicon gets a public direct download. |

## Safe improvements implemented in this validation milestone

- Legacy regression fixtures for fonts, spacing, numbering, marker positions and multi-page
  order, with Python references and Dart parity tests.
- Specific error for legacy `•`-only PDFs; all previously usable legacy fixtures unchanged.
- Update-checker SemVer, architecture, rate-limit, HTTPS and response-size hardening, with
  local HTTP tests.
- Release asset naming consistency for macOS x64 and release-workflow architecture check.
- Reports and documentation updated.

## Areas reviewed with no change required

- SQLite backup-before-migration, daily automatic backup, WAL fallback and busy timeout.
- Mobile app-private PDF copies and bounded rendered-page/question caches.
- CSV formula-injection protection and path sanitisation.
- Keyboard shortcuts, focus rings, responsive layouts and accessibility labels exercised by
  the existing UI tests.
