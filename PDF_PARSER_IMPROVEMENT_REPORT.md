# PDF Parser Improvement Report

Date: 2026-12-31

## Changes

1. **New format-profile layer (Python and Dart)**
   - `pdf_format.py` and `flutter/lib/pdf/pdf_format.dart` implement the same evidence-based
     detector, gluer, column orderer, role assignment and validation.
   - `pdf_parser.parse_questions(items)` / `parseQuestions(items)` select the legacy path
     when only `•`/`√` markers are present, otherwise try the new profiles, then fall back
     to the legacy grouping for the old error semantics.
   - `loadQuestions` / `load_questions` now use `parseQuestions` / `parse_questions`.
   - The legacy `group_questions` / `groupQuestions` functions are unchanged so the existing
     differential fixtures and the private real-PDF baseline remain exact.

2. **Safety validation**
   - New profiles require at least two options, exactly one correct option per question and
     strictly increasing question numbers.
   - A legacy document with options but no `√` marker anywhere is rejected instead of
     producing an all-wrong key.
   - Every rejection raises a user-facing error with the question number and remediation.
     No cache entry is written for a rejected PDF.

3. **Parse cache invalidation**
   - `PARSER_VERSION` / `AppConfig.parserVersion` changed from `1` to `2` so old cache files
     are ignored and rebuilt with the new parser.
   - The Python-generated cache fixture was renamed to `.v2.json.gz`.

4. **Tests and fixtures**
   - Added `tests/test_pdf_formats.py` (17 tests) covering all new fixtures and edge cases:
     multiple correct marks, cross marks only, empty circles only, lettered suffix marks,
     non-increasing numbers, one-option questions, marker gluing, legacy compatibility and
     legacy bullet-only rejection.
   - Added `flutter/test/pdf/pdf_format_test.dart` (mirrors the Python cases) and
     `flutter/test/pdf/pdf_format_parity_test.dart` (Dart/PDFium against Python references
     for five new PDF fixtures).
   - Added the fixture generator `flutter/tool/pdf_parity/make_format_fixtures.py` using the
     bundled Noto fonts.

## Files changed

- Python: `pdf_format.py` (new), `pdf_parser.py`, `config.py`
- Dart: `flutter/lib/pdf/pdf_format.dart` (new), `flutter/lib/pdf/pdf_parser.dart`,
  `flutter/lib/pdf/pdf_loader.dart`, `flutter/lib/core/config.dart`
- Fixtures/tools: `flutter/test/fixtures/pdf/format_*.pdf`,
  `flutter/test/fixtures/reference_format/*.json`,
  `flutter/tool/pdf_parity/make_format_fixtures.py`
- Tests: `tests/test_pdf_formats.py`, `flutter/test/pdf/pdf_format_test.dart`,
  `flutter/test/pdf/pdf_format_parity_test.dart`, updated cache-version assertions in
  `tests/test_core.py`, `flutter/test/core/config_test.dart`,
  `flutter/test/pdf/pdf_loader_test.dart`

## Verification

- Python: `python -m unittest discover -s tests -v` → **58 tests OK**.
- Dart format: `dart format --output=none --set-exit-if-changed lib test integration_test tool`
  → clean.
- Flutter analyzer: `flutter analyze` → **No issues found**.
- Targeted Flutter tests: format unit tests, format fixture parity tests, loader tests,
  existing `pdf_parity_test.dart`, Settings tests and responsive tests pass.
- The private 166-page real PDF baseline test is unchanged and passes when the private files
  are present (skipped in the public branch).
