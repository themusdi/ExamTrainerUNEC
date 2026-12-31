# Product Quality Audit

Date: 2026-12-31
Scope: Flutter app (Windows, Linux, macOS, Android, iOS), Python reference parser and
shipping configuration. Based on repository inspection and the local test runs in this
milestone.

## Critical

No new critical defects were found in the audited scope. The existing security controls
(parameterised SQLite access, path sanitisation, CSV injection protection, signing/secrets
separation, HTTPS release workflow) remain in place.

## High

| ID | Finding | Status |
|---|---|---|
| H1 | PDF parsing recognised only `•`/`√`. Other marker systems produced either no questions or, for `•`-only files, questions with an all-wrong answer key and no error. | **Fixed** with evidence-based format profiles and strict validation (see `PDF_FORMAT_COMPATIBILITY_REPORT.md`). |
| H2 | There was no in-app way to discover newer stable releases or a safe platform-specific download link. | **Implemented** in Task 4 (Settings “Updates” card, background check, platform asset selection, no automatic install). |
| H3 | Parser errors were generic (“No questions were found”) for recognisable but unsupported layouts, giving no recovery path. | **Fixed**: actionable errors list supported markers, identify the failing question and state when colour/highlight-only PDFs cannot be read. |

## Medium

| ID | Finding | Status |
|---|---|---|
| M1 | A PDF with options but no correct marker could be imported silently. | **Fixed**: rejected for both legacy and new profiles; no cache entry is written. |
| M2 | A startup update check must not delay startup or break offline use. | **Fixed**: check runs after `runApp` with `unawaited`, 8-second timeout, errors swallowed, 24-hour interval. |
| M3 | Offering a wrong-architecture installer is worse than offering none. | **Fixed**: asset selection matches architecture tokens; mismatched assets fall back to the release page. |
| M4 | iOS users cannot install an IPA directly; suggesting one would be misleading. | **Fixed**: iOS never receives an IPA link and shows App Store/TestFlight guidance. |
| M5 | All platform icons are still the default Flutter icon; the owner-supplied logo is absent. | **Blocked on user asset**. Pipeline, validation and build-reference checks are ready (`LOGO_INTEGRATION_REPORT.md`). |
| M6 | Cache invalidation when parser behaviour changes. | **Fixed**: `PARSER_VERSION` bumped to 2 in Python and Dart; old cache files are ignored. |
| M7 | Settings golden image changed because the Updates card is new. | **Fixed**: the affected golden was regenerated; responsive and widget tests pass. |

## Low

| ID | Finding | Status |
|---|---|---|
| L1 | The in-app empty-state/help text still describes only the original `•`/`√` layout. | **Open (documented)**. The help text is parity-tested against the Python reference fixture; changing it requires updating both reference and fixture. Error messages and README describe the full supported set now. |
| L2 | Update availability is shown only in Settings, not as a global banner or notification. | **Proposed** (new UI behaviour; needs approval). The current design avoids intrusive startup prompts. |
| L3 | There is no one-click diagnostics/log export. | **Proposed** (new feature; needs approval). Manual update checks show clear error text in Settings. |
| L4 | Android uses legacy launcher mipmaps, not an adaptive icon (`ic_launcher_foreground`/background XML). | **Deferred** until the real logo is supplied; the current pipeline covers every existing build reference. |
| L5 | The macOS DMG asset name has no architecture token, so an arm64 Mac may receive an x64-named DMG; the checker cannot tell from the archive name alone. | **Owner action**: publish an arm64/universal DMG with an architecture token in the file name, or document macOS architecture support. Until then the asset is treated as arch-neutral. |
| L6 | Physical-device, clean-machine, real-device upgrade and wider real-PDF checks remain incomplete. | **Owner/environment action** (unchanged from the previous readiness state). |

## Safe improvements implemented in this milestone

- Evidence-based PDF format detection, validation and clear errors, with Python/Dart parity.
- Parse-cache version bump and legacy parse-safety guard.
- Non-blocking, rate-limit-aware, offline-safe update checker with a manual Settings action.
- HTTPS-only external link opening and a bounded update response size.
- Asset verification/preparation tooling for all platform icons and build references.
- Documentation updated: `README.md`, `docs/SECURITY.md`, `docs/KNOWN_LIMITATIONS.md` and the
  six milestone reports.

## Areas reviewed with no change required

- SQLite backup-before-migration, daily automatic backup, WAL fallback and busy timeout.
- Mobile app-private PDF copies and bounded rendered-page/question caches.
- Existing CSV formula-injection protection and path sanitisation.
- Existing keyboard shortcuts, focus rings, responsive layouts and accessibility labels
  exercised by the existing UI tests (all passing).
- No unrelated features or scope expansion were added.
