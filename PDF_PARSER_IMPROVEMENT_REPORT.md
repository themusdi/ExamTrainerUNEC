# PDF Parser Improvement Report

Date: 2026-12-31 (validation follow-up)

## Changes

1. **New format-profile layer (Python and Dart)**
   - `pdf_format.py` and `flutter/lib/pdf/pdf_format.dart` implement the same evidence-based
     detector, gluer, column orderer, role assignment and validation.
   - `pdf_parser.parse_questions(items)` / `parseQuestions(items)` select the legacy path
     when only `•`/`√` markers are present, otherwise try the new profiles, then fall back
     to the legacy grouping for the old error semantics.
   - `loadQuestions` / `load_questions` use `parseQuestions` / `parse_questions`.
   - The legacy `group_questions` / `groupQuestions` functions are unchanged so the existing
     differential fixtures and private real-PDF baseline remain exact.

2. **Safety validation**
   - New profiles require at least two options, exactly one correct option per question and
     strictly increasing question numbers.
   - A legacy document with options but no `√` anywhere is rejected with a specific
     “legacy bullet … empty answer key” message.
   - Every rejection raises a user-facing error with the question number and remediation.
     No cache entry is written for a rejected PDF.

3. **Backward-compatibility validation**
   - Compared the saved original parser with the current implementation on every historical
     fixture and the private 166-page real PDF.
   - All historical fixtures with a usable answer key remain identical; the real baseline
     still matches (700 questions, 5555 items).
   - The only accepted-before/rejected-now case is a legacy `•`-only PDF with no `√`, which
     previously produced an all-wrong key. This is an intentional safety change.
   - Added legacy regression fixtures and Python references; see
     `PDF_FORMAT_COMPATIBILITY_REPORT.md`.

4. **Parse cache invalidation**
   - `PARSER_VERSION` / `AppConfig.parserVersion` is 2; old cache files are ignored.

5. **Tests and fixtures**
   - `tests/test_pdf_formats.py` — 22 tests: new format fixtures, legacy fixture parity,
     all historical legacy fixtures unchanged, legacy bullet-only specific error and
     synthetic edge cases.
   - `flutter/test/pdf/pdf_format_test.dart` — 16 unit tests.
   - `flutter/test/pdf/pdf_format_parity_test.dart` — 10 tests for PDF fixtures against
     Python references, including legacy fixtures and the bullet-only rejection fixture.
   - `flutter/test/pdf/pdf_parity_test.dart` — historical group parity plus a new
     `parseQuestions` legacy-path parity test; the private real-PDF baseline test runs when
     the private files are present.
   - Generators: `flutter/tool/pdf_parity/make_format_fixtures.py` and
     `flutter/tool/pdf_parity/make_legacy_fixtures.py`.

## Files changed

- Python: `pdf_format.py`, `pdf_parser.py`, `config.py`
- Dart: `flutter/lib/pdf/pdf_format.dart`, `flutter/lib/pdf/pdf_parser.dart`,
  `flutter/lib/pdf/pdf_loader.dart`, `flutter/lib/core/config.dart`
- Fixtures/tools: `flutter/test/fixtures/pdf/*.pdf`,
  `flutter/test/fixtures/reference_format/*.json`,
  `flutter/tool/pdf_parity/make_format_fixtures.py`,
  `flutter/tool/pdf_parity/make_legacy_fixtures.py`
- Tests: `tests/test_pdf_formats.py`, `flutter/test/pdf/pdf_format_test.dart`,
  `flutter/test/pdf/pdf_format_parity_test.dart`, `flutter/test/pdf/pdf_parity_test.dart`,
  `flutter/test/pdf/real_pdf_baseline_test.dart` (unchanged, passing),
  `flutter/test/pdf/pdf_loader_test.dart`

## Verification

- Python: `python -m unittest discover -s tests -v` → **63 tests OK**.
- Dart format check: clean.
- Flutter analyzer: no issues.
- Full Flutter suite: **686 passed, 3 skipped**.
- Targeted PDF parity tests (historical fixtures, private real-PDF baseline and new legacy
  fixtures): passed. See `UPDATED_RELEASE_READINESS_REPORT.md`.
