# PDF Format Compatibility Report

Date: 2026-12-31 (validation follow-up)

## Backward-compatibility investigation

The original parser (`pdf_parser.py` before `c949480`) was compared with the current Python
implementation and the Dart/PDFium port. The comparison used the saved original parser, every
historical fixture in `flutter/test/fixtures/pdf/`, and the private 166-page UNEC baseline
(`example/UNEC__1766473181.pdf`, SHA-256
`a047616e00fcfc6544d4446c6c3906e20b95535deaf6cffedfd678bfb972a162`).

Findings:

- The original parser only recognised `^\\d{1,5}\\.` question numbers at `x0 < 20` and
  `•`/`√` markers at `x0 < 45`. A marker text of exactly `•` or `√` was glued to a label
  at a higher `x0` and within 9 pt vertically.
- All historical fixtures that produced at least one question with a usable answer key
  (`sample_40`, `azerbaijani`, `form_xobject`, `images_formulas`, `layout_quirks`,
  `mixed_fonts`, `rotated_text`, `rotations`, `spacing_kerning`, `two_columns`,
  `unusual_numbering`) produce **identical** questions, option order and answer flags on
  the legacy path. `layout_quirks` keeps its all-wrong question and `unusual_numbering`
  keeps its two-correct question, exactly as the original parser returned them.
- The private 166-page real PDF baseline still matches exactly: 700 questions, 5555 items,
  4487 text lines, 1081 images and identical fingerprints.
- A legacy PDF with only `•` options and **no `√` anywhere** was accepted by the original
  parser, but every option was marked wrong. That is not a usable answer key. The current
  parser rejects this case with a specific error. This is an **intentional safety change**,
  not a regression for any PDF that previously produced a usable key.
- A legacy CM/colour-only PDF with drawn shapes or no markers produced zero questions or
  unusable text in the original parser. It is now rejected with a clear error.
- A legacy PDF where some questions have no `√` but other questions do is still accepted
  unchanged, preserving the original output. The new strict validation applies only to
  non-legacy profiles.

### Historical fixture result table

| Fixture | Original questions | Current legacy path |
|---|---:|---|
| `azerbaijani.pdf` | 4 | identical |
| `form_xobject.pdf` | 2 | identical |
| `images_formulas.pdf` | 4 | identical |
| `layout_quirks.pdf` | 4 | identical |
| `mixed_fonts.pdf` | 3 | identical |
| `rotated_text.pdf` | 2 | identical |
| `rotations.pdf` | 2 | identical |
| `sample_40.pdf` | 40 | identical |
| `spacing_kerning.pdf` | 4 | identical |
| `two_columns.pdf` | 3 | identical (right column stays ignored by the legacy thresholds, as before) |
| `unusual_numbering.pdf` | 6 | identical |
| `crop_img_offset_rot0/90.pdf`, `media_img_offset_rot0/90.pdf`, `rotated.pdf` | 0 | rejected with a layout error instead of “no questions”; no PDF was importable before |
| `no_questions.pdf`, rotated variants with 0 questions | 0 | returns no questions → same “No questions were found” error |
| `format_*.pdf` (new layouts) | not supported | supported or rejected by the new profiles |

The legacy path itself (`group_questions` / `groupQuestions`) was not changed.

## Formats supported

### Legacy layout (`profile: legacy`)

- Question number `^\\d{1,5}\\.` at `x0 < 20`; leading zeros are accepted (`007.`).
- Options start with `•` (wrong) or `√` (correct) at `x0 < 45`.
- Marker-only text on a nearby baseline (`x0 < 80`, vertical centre distance `< 9` pt) is
  glued to its label.
- Marker and label in one text run, tight spacing, wide spacing, wrapped option lines,
  images/formulas inside stems or options, different fonts and multi-page documents are
  preserved.
- Legacy parsing uses page absolute coordinates, not column detection. A right-hand column
  with markers beyond `x0 = 45` is not recognised, exactly as before. Use the new column
  profile for clearly separated columns.

### Non-legacy profiles (`profile: symbol-or-letter`)

| Style | Example | Identifier |
|---|---|---|
| dotted | `12. Question` | `dot` |
| right parenthesis | `12) Question` | `rparen` |
| parenthesised | `(12) Question` | `paren` |
| colon | `12: Question` | `colon` |

Marker families: check marks `√ ✓ ✔ ☑ ✅` (correct); filled shapes `● ■ ◉ ⬤`
(selected/correct only when exactly one per question); empty shapes `○ □ ☐ ◯ ◦ ◻ ▫`
(not selected); cross marks `× ✗ ✘ ✖` (wrong only when an independent correct mark
exists); neutral bullets `• ▪ · – - *`; letter labels `A)`, `(B)`, `C.`, `D:` with an
optional leading/trailing mark; trailing marks on answer text.

A non-legacy layout is accepted only when it has at least one question, strictly increasing
question numbers, at least two options per question, exactly one correct option per question
and a consistent marker meaning. Clearly separated columns are ordered left-to-right per
page. Marker-only items on a nearby baseline are glued to their label.

## Rejected cases and error messages

All refusals raise `PDFLoadError` (Python) / `PdfLoadError` (Flutter); no partial set is
returned and no parse cache is written.

| Case | Error summary |
|---|---|
| Legacy `•` options with no `√` anywhere | “uses the legacy bullet (•) options but has no check mark (√)… will not import it with an empty answer key” |
| Colour/highlight-only or drawn-shape-only answers | “no correct-answer mark was found” + supported marks + note that colour/highlight PDFs cannot be read |
| Lettered options with no correctness mark | “no correct-answer mark was found” |
| Only empty circles/boxes | “uses only empty circles/boxes … cannot be identified” |
| Cross marks only | “cross marks … but no correct-answer marker was found” |
| Same neutral bullet for all options (non-legacy path) | “same bullet symbol without a clear correct-answer marker” |
| Two or more correct marks in one question | “Question N has X options marked as correct” |
| No correct mark in one question | “Question N has no option marked as the correct answer” |
| Fewer than two options | “Question N has X recognised answer option(s); at least 2 are required” |
| Duplicate or non-increasing question numbers | “Question numbers do not increase consistently (…)” |
| Numbered lines with no option pattern | Recognition error with supported layouts and conversion hint |
| Side-by-side columns merged into one extracted text line | Rejected by structure validation (cannot be separated safely) |

The parser never reinterprets an ambiguous marker as correct or wrong. Legacy `•`-only files
are rejected rather than imported with an all-wrong key.

## Fixtures and regression coverage

New deterministic legacy fixtures generated by
`flutter/tool/pdf_parity/make_legacy_fixtures.py` (bundled Noto fonts; no system font
package):

- `legacy_fonts_spacing.pdf` — Times/Helvetica/Courier/Noto, bold/italic, tight and wide
  spacing, marker+label in one run, Azerbaijan diacritics.
- `legacy_marker_positions.pdf` — numbering at `x=0.5` and `x=19.5`, markers at `x=0.5`,
  `x=30`, `x=44`, `x=44.5`, labels at `x=52` and `x=79`, glued baseline offsets, leading-zero
  and five-digit numbering, wrapped options, second page.
- `legacy_multipage.pdf` — four questions across two pages.
- `legacy_bullets_without_correct.pdf` — negative fixture: `•` only, no `√`.

Python references for the positive fixtures are in
`flutter/test/fixtures/reference_format/legacy_*.json`. Existing format fixtures remain:
`format_checkmarks`, `format_filled_circles`, `format_boxes`, `format_letters`,
`format_two_columns`, `format_unsupported_letters`. The existing historical references in
`flutter/test/fixtures/reference/` are unchanged.

Tests:

-   `tests/test_pdf_formats.py` — **22 tests**: legacy fixture parity, all historical legacy
  fixtures unchanged, legacy bullet-only specific error, new format fixtures, synthetic
  edge cases.
- `flutter/test/pdf/pdf_format_test.dart` — 16 unit tests.
- `flutter/test/pdf/pdf_format_parity_test.dart` — 10 tests: legacy and non-legacy PDF
  fixtures against Python references, plus the negative legacy fixture.
- `flutter/test/pdf/pdf_parity_test.dart` — historical group parity plus a new
  `parseQuestions` legacy-path parity test; the private real-PDF baseline test runs when
  the private files are present and passed in this workspace.

## Extensibility and constraints

New formats are added by extending the marker sets or numbering table and, if needed, a
profile next to `detect_and_group` / `detectAndGroup`. Validation and grouping are shared.
Detection is local only: no machine learning, paid API, network call or PDF re-rendering.
