# Product Quality Audit

Date: 2026-12-31 (validation follow-up)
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
| H4 | Update-checker edge cases: loose SemVer parsing, `x86_64` matching `x86`, arch-neutral desktop files treated as compatible, response cap checked only after full read, secondary rate limits not classified, non-HTTPS release/asset URLs accepted, macOS DMG had no architecture token. | **Fixed** in the validation milestone: strict SemVer 2.0.0, token-aware architecture matching, strict desktop arch match, streaming byte cap, primary/secondary rate-limit detection, HTTPS filtering, and a `-macos-x64.dmg` release asset with a binary architecture check. |

## Medium

| ID | Finding | Status |
|---|---|---|
| M1 | A PDF with options but no correct marker could be imported silently. | **Fixed**: rejected for legacy and new profiles; the legacy error is specific; no cache entry is written. |
| M2 | A startup update check must not delay startup or break offline use. | **Fixed**: runs after `runApp` with `unawaited`, 8-second timeout, errors contained, 24-hour interval; damaged stored interval values cannot block a check. |
| M3 | Offering a wrong-architecture installer is worse than offering none. | **Fixed**: strict desktop architecture matching; Apple Silicon and ARM Linux get the release page. |
| M4 | iOS users cannot install an IPA directly; suggesting one would be misleading. | **Fixed**: iOS never receives an IPA link and shows App Store/TestFlight guidance. |
| M5 | All platform icons are still the default Flutter icon; the owner-supplied logo is not available as a file. | **Blocked on user asset.** A logo image was shown in chat, but its bytes were not accessible in the workspace. Pipeline, validation and build-reference checks are ready (`LOGO_INTEGRATION_REPORT.md`). Nothing was fabricated. |
| M6 | Cache invalidation when parser behaviour changes. | **Fixed**: `PARSER_VERSION` bumped to 2 in Python and Dart; old caches are ignored. |
| M7 | Settings golden image changed because the Updates card is new. | **Fixed**: golden regenerated; related widget and responsive tests pass. |
| M8 | macOS release asset could not be distinguished by architecture. | **Fixed**: release asset is `exam-trainer-<version>-macos-x64.dmg`; release job verifies `x86_64`; update checker does not offer it to arm64. |

## Low

| ID | Finding | Status |
|---|---|---|
| L1 | The in-app empty-state/help text still describes only the original `•`/`√` layout. | **Open (documented)**. Error messages and README describe the full supported set. Changing parity-tested help text requires updating both references. |
| L2 | Update availability is shown only in Settings, not as a global banner or notification. | **Proposed** (new UI behaviour; needs approval). |
| L3 | There is no one-click diagnostics/log export. | **Proposed** (new feature; needs approval). |
| L4 | Android uses legacy launcher mipmaps, not an adaptive icon. | **Deferred** until the logo file is applied. |
| L5 | `two_columns.pdf` legacy parity keeps the original parser's left-column-only thresholds; right-column options beyond `x0=45` are ignored. | **Documented**, not changed: a legacy-layout compatibility rule. Use the new column profile for clearly separated columns. |
| L6 | Physical-device, clean-machine, real-device upgrade and wider real-PDF checks remain incomplete. | **Owner/environment action** (unchanged). |
| L7 | No arm64/universal macOS build is published. | **Owner action**: build and publish an arm64 or universal DMG with a matching asset name before Apple Silicon users get a direct download. |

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
