# PDF Format Compatibility Report

Date: 2026-12-31

## Audit of the previous parser

The Python reference parser (`pdf_parser.py`) and its Dart/PDFium port
(`flutter/lib/pdf/pdf_parser.dart`) were byte-for-byte equivalent in behaviour and assumed
one fixed layout:

- question starts with `^\d{1,5}\.\s*(.*)$` at `x0 < 20` pt;
- option starts with a first character `•` or `√` at `x0 < 45` pt, glued to a nearby label
  on a different baseline (`x0 < 80`, centre distance `< 9` pt);
- `√` means correct, everything else is wrong;
- question numbers do not need to be increasing;
- a question can silently have zero or multiple correct options;
- a PDF with only `•` bullets produced questions with no correct answer and no error.

That covered the existing corpus (the supplied UNEC PDF and all synthetic fixtures) but
rejected or silently mis-read other common exam layouts.

## Formats now supported

The original layout stays on the verbatim legacy path and produces identical output.
Additional formats use evidence-based profiles implemented identically in
`pdf_format.py` and `flutter/lib/pdf/pdf_format.dart`.

### Question numbering

| Style | Example | Identifier |
|---|---|---|
| dotted | `12. Question` | `dot` |
| right parenthesis | `12) Question` | `rparen` |
| parenthesised | `(12) Question` | `paren` |
| colon | `12: Question` | `colon` |

The style with the most consistent question starts is selected. Question starts must form
one or more consistent left-margin/column clusters.

### Option and correctness markers

| Marker family | Characters | Meaning when validated |
|---|---|---|
| Check marks | `√ ✓ ✔ ☑ ✅` | correct |
| Filled shapes | `● ■ ◉ ⬤` | selected/correct (must be exactly one per question) |
| Empty shapes | `○ □ ☐ ◯ ◦ ◻ ▫` | not selected |
| Cross marks | `× ✗ ✘ ✖` | wrong (only used with an independent correct marker) |
| Neutral bullets | `• ▪ · – - *` | not correct |
| Letter labels | `A)`, `a.`, `(B)`, `C:` with optional leading/trailing marker | label is removed; marker decides correctness |
| Answer text suffix | `Baku ✓` | suffix marker decides correctness |

Marker meaning is not fixed by the glyph alone where the layout is ambiguous: filled
circles/boxes are only accepted as "correct" when exactly one appears per question and the
other options use empty/other markers. If both `✓` and `☑` mark the same question, the
document is rejected instead of picking one.

### Layout

- Single-column layouts are read top-to-bottom by page.
- Clearly separated columns are detected from clustering question-start x positions.
  Columns are read left-to-right per page, then down each column.
- Marker-only items drawn on a slightly different baseline are glued to their label
  (`x` difference `< 60` pt, vertical centre difference `< 9` pt).
- Images/formulas remain part of the stem or option, as before.

### Confidence checks and validation

A non-legacy profile is accepted only when:

1. at least one question is recognised;
2. question numbers increase strictly;
3. every question has at least two recognised options;
4. every question has exactly one option identified as correct;
5. the marker meaning is consistent for the whole document.

The legacy profile is preserved for existing corpus compatibility, with one safety guard:
a legacy document that has options but no `√` anywhere is rejected instead of returning
an all-wrong answer key.

## Unsupported cases and error behaviour

All refusals raise `PDFLoadError` (Python) / `PdfLoadError` (Flutter) with an actionable
message. No partial or guessed question set is returned and no cache is written.

| Case | Detection | Error shown (summary) |
|---|---|---|
| Colour/highlight-only or drawn-shape-only answers | No text marker family found | "no correct-answer mark was found" + list of supported marks + note that colour/highlight PDFs cannot be read reliably |
| Lettered options with no correctness mark | Letter labels only | "no correct-answer mark was found" |
| Only empty circles/boxes | Empty family only | "uses only empty circles/boxes … cannot be identified" + what to add |
| Cross marks only | Cross family without correct marker | "cross marks … but no correct-answer marker was found" |
| Same bullet for all options | Neutral family only | "same bullet symbol without a clear correct-answer marker" |
| Two or more correct marks in one question | Validation | "Question N has X options marked as correct" + use exactly one |
| No correct mark in one question | Validation | "Question N has no option marked as the correct answer" |
| Fewer than two options | Validation | "Question N has X recognised answer option(s); at least 2 are required" |
| Non-increasing/duplicate question numbers | Validation | "Question numbers do not increase consistently (…)" |
| Numbered lines recognised but no option pattern | Profile fallback | Recognition error with the supported layouts and conversion hint |
| Side-by-side columns whose text lines are merged into one extracted line | Cannot be separated from line text | Detected as invalid option/question structure and rejected with a recognition error |
| Rotated text-only pages that the legacy parser already returned as zero questions | Existing behaviour | Same "No questions were found" error unless the rotated text forms a valid new layout |

## Fixtures and regression coverage

Existing legacy fixtures and the private real-PDF baseline are unchanged.

New deterministic PDF fixtures in `flutter/test/fixtures/pdf/`:

- `format_checkmarks.pdf` – `1.` numbering, `✓` / `○`
- `format_filled_circles.pdf` – `1)` numbering, `●` / `○`
- `format_boxes.pdf` – `(13)` numbering, `☑` / `☐`
- `format_letters.pdf` – `✓ A) …` lettered options
- `format_two_columns.pdf` – staggered two-column layout with `✓` / `○`
- `format_unsupported_letters.pdf` – lettered options without marks (must fail)

Python references are in `flutter/test/fixtures/reference_format/`; the generator is
`flutter/tool/pdf_parity/make_format_fixtures.py` (bundled Noto fonts, no system fonts).

Tests:

- `tests/test_pdf_formats.py` – 17 tests (fixtures and synthetic edge cases)
- `flutter/test/pdf/pdf_format_test.dart` – unit tests for every profile and rejection
- `flutter/test/pdf/pdf_format_parity_test.dart` – Dart/PDFium vs Python fixture parity

## Extensibility

New formats are added by extending the marker sets / numbering table and, if needed, adding
a profile function next to `detect_and_group`. Validation and grouping are shared, so an
existing profile is not changed when a new marker family is added. Profiles are local only:
no machine learning, paid API, network call or PDF re-rendering is used.
