# Real PDF Parity Report

Validation of the Dart/PDFium extractor and parser (`flutter/lib/pdf/`) against the
unmodified Python parser (`pdf_parser.py` + pdfplumber 0.11.11 / pdfminer.six
20260107) for the M1 compatibility gate.

The Python parser was not modified. No extraction threshold or tolerance was
changed to make the comparison pass.

## PDFs tested

### Real UNEC exam file

| Field | Value |
| --- | --- |
| File | `example/UNEC__1766473181.pdf` |
| Size | 9,234,236 bytes |
| SHA-256 | `a047616e00fcfc6544d4446c6c3906e20b95535deaf6cffedfd678bfb972a162` |
| Pages | 166 |
| Producer | iText 5.3.3 (CreationDate/ModDate 2025-12-22) |
| Page box | MediaBox = CropBox = `[0, 0, 595, 842]`, `/Rotate` 0 on all pages |
| Fonts | Type0 CID font `TJGBTI+TimesNewRomanPSMT` (Identity-H, embedded CIDFontType2 subset, ToUnicode CMap) and Type1 `Times-Bold` (WinAnsiEncoding) |
| Content | 4,487 text lines, 1,081 images, 700 parsed questions |

### Structural fixtures

The 12 previous synthetic fixtures were re-run, plus 8 new fixtures that cover
boxes with a non-zero origin, page rotation, images and form XObjects together:

`crop_img_offset_rot0`, `crop_img_offset_rot90`, `crop_img_offset_rot180`,
`crop_img_offset_rot270`, `media_img_offset_rot0`, `media_img_offset_rot90`,
`media_img_offset_rot180`, `media_img_offset_rot270`.

Each contains text, a directly drawn image and a form XObject with text and an
image. `crop_*` sets a CropBox with origin (50, 80) inside a letter MediaBox;
`media_*` sets a MediaBox with origin (20, 40) and shifts the content with it.
All four page rotations are covered.

## Comparison results

Tooling: `flutter/tool/pdf_parity/dump_reference.py` (Python reference) and
`flutter/tool/pdf_parity/dump_dart.dart` (Dart/PDFium) compared with
`compare.py` (coordinates tolerance 0.75 pt; line text, item stream, questions
and SHA-1 fingerprints must be exactly equal).

### Real UNEC PDF - final result

| Check | Python reference | Dart/PDFium | Result |
| --- | --- | --- | --- |
| Pages | 166 | 166 | Match |
| Text lines | 4,487 | 4,487 | Match (text, order, geometry) |
| Images | 1,081 | 1,081 | Match (count, order, geometry) |
| Item stream | 5,555 | 5,555 | Match |
| Questions | 700 | 700 | Match (count, order, numbers) |
| Question text and options | - | - | Match |
| Question boundaries | - | - | Match |
| Image association | - | - | Match (identical item stream) |
| Fingerprints | 700 | 700 | All identical |
| Max coordinate difference | - | - | **0.320 pt** (page 36, line 17, bottom) |

`compare.py`: `OK lines=4487 images=1081 questions=700 maxΔ=0.320pt`.

### Structural fixtures

All 20 fixtures are `OK`: exact line text, item stream, questions and
fingerprints; maximum coordinate difference 0.003 to 0.540 pt. All 8 new
offset-box/rotation/image/form fixtures have maxΔ 0.204 pt.

## Exact discrepancies found

### 1. Line-end hyphen decoded as U+0002 (real UNEC PDF)

Initial comparison on the real PDF found 54 differences in 2 lines, all caused
by the same character:

- Page 62, line 11 (question 288 stem):
  - Reference: `... bütün hissələri bir-`
  - Dart: `... bütün hissələri bir\x02`
  - `x1`: reference 583.190 pt, Dart 589.860 pt (6.670 pt wider)
- Page 71, line 18 (question 332 stem):
  - Reference: `... (R-universal qaz sabiti, M-`
  - Dart: `... (R-universal qaz sabiti, M\x02`
  - `x1`: reference 585.120 pt, Dart 591.790 pt (6.670 pt wider)
- The wider line changed `maxx` on page 71 from 585.120 to 591.790 pt for every
  item on that page (24 item maxx differences plus question-level copies).
- Question 288 and question 332 texts differed, so their fingerprints differed.
  Question counts, ordering, option structure, other 698 fingerprints, images
  and boundaries were already identical.

**Cause:** PDFium deliberately replaces a hyphen it identifies at a line end
with the soft-hyphen marker U+0002 in `FPDFText_GetUnicode`. The glyph is
CID `0x0010` in the Identity-H ToUnicode CMap, mapped to U+002D, with /W width
333 (3.33 pt at 10 pt). Because PDFium returned U+0002, the engine also looked
up a glyph width for U+0002, got the default 10.0 pt (instead of 3.33 pt), and
reported the wrong advance. pdfplumber/pdfminer keep the real hyphen text and
width. PDFium exposes `FPDFText_IsHyphen` to identify this marker.

**Fix:** in `flutter/lib/pdf/pdfium_engine.dart`, when the code is U+0002 and
`FPDFText_IsHyphen(tp, i)` is true, restore the character to U+002D before the
glyph-width lookup and text emission. No threshold was changed.

**After fix:** real PDF comparison is fully OK (`maxΔ = 0.320 pt`), including
both lines, page 71 `maxx`, all 700 questions and all fingerprints.

### 2. CropBox/MediaBox origin and rotated offset boxes (synthetic investigation)

The original M1 code used CropBox when present and subtracted that box origin
from text coordinates. It also did not subtract the box origin from image
boxes. This differs from the Python reference:

- pdfminer/pdfplumber layout coordinates use the **MediaBox**, not CropBox.
- pdfminer applies a rotation CTM based on the raw MediaBox corners.
- pdfplumber then adds its MediaBox x/top adjustment in
  `Page.process_object`, which also matters when the MediaBox has a non-zero
  origin.
- Images use the same layout transform as text.

Observed before the fix (for example):

- `crop_offset_rot0`: page size ref 612 x 792 vs Dart 495 x 660; text x shifted
  50 pt, top shifted 51.796 pt.
- `media_offset_rot0`: text x shifted 20 pt, top shifted 39.796 pt.
- Rotated offset pages: shifts between 20 and 47 pt and wrong page dimensions.
- Image boxes and form-XObject images had the same origin error.

**Fix:** replaced the rotation helper with `_pdfBoxToLayout`, a direct port of
pdfminer's page CTM plus pdfplumber's MediaBox adjustment, using PDFium's raw
MediaBox values and absolute PDF user-space geometry for both text and images.
CropBox is now only a fallback if MediaBox cannot be read. The 8 new fixtures
were added to `flutter/test/fixtures/` as regression tests.

## CID/Type0 fonts, crop-box origins and unusual structures

- **CID/Type0 fonts:** the real UNEC PDF uses a Type0 font with
  Identity-H encoding, embedded CIDFontType2 subset (3,415 glyphs) and a
  ToUnicode CMap mapping CIDs to Latin, Azerbaijani, Cyrillic and Greek
  characters and symbols. Text, geometry, line breaks and fingerprints match
  the Python reference for all 4,487 lines after the hyphen fix. The embedded
  font has no `cmap` table, so ToUnicode is the only text mapping.
- **Crop-box and MediaBox origins:** verified for CropBox origin (50, 80),
  MediaBox origin (20, 40), and all four `/Rotate` values. All 8 fixtures match
  within 0.204 pt.
- **Unusual structures:** pages with `/Rotate` 0/90/180/270, rotated text inside
  upright pages, text/images inside form XObjects, multiple embedded font runs,
  line-end hyphens, TJ kerning/spacing and a 1,500-question synthetic file were
  covered by the existing fixtures; the real file adds a production iText PDF
  with mixed fonts, formulas and 1,081 images.
- One synthetic artifact was observed: `rotations.pdf` pages 1 and 3 render
  blank in PDFium because that fixture places its content outside the visible
  MediaBox (pdfplumber coordinates x0 ≈ 626 while page width is 595). This is a
  fixture construction artifact, not an extraction or rendering defect. The
  in-bounds rotated offset fixtures render normally.

## PDFium page rendering

`flutter/tool/pdf_parity/render_check.dart` renders pages with
`FPDFBitmap_Create` + `FPDFBitmap_FillRect` + `FPDF_RenderPageBitmap` at scale
1.0 and counts non-white pixels.

- Real UNEC PDF: **166/166 pages rendered, 0 blank pages**; ink pixels per page
  998 (minimum) to 54,398 (maximum), 4,547,198 total.
- Also rendered with ink: `sample_40.pdf` (6/6 pages), `form_xobject.pdf`,
  `media_img_offset_rot90.pdf`, `crop_img_offset_rot270.pdf`.
- Verified only on Linux x64 in this VM. Rendering on Windows, macOS, Android
  and iOS was not executed here.

## Checks run

After the changes:

- `flutter analyze`: clean.
- `dart format --output=none --set-exit-if-changed lib test tool`: clean.
- `flutter test`: **91 tests pass** (the 83 existing tests plus 8 new offset-box
  parity fixtures).
- `compare.py` on the real PDF: `OK` as listed above.
- `compare.py` on all 20 fixtures: all `OK`.
- `render_check.dart` on the real PDF: 166/166 pages render with ink.

## Remaining limitations

- Only one real UNEC PDF was supplied. Other real exam PDFs (other producers,
  fonts, layouts, scanned pages, encrypted files, columns, tables or damaged
  files) were not available, so real-world compatibility is verified for this
  file and the synthetic structural corpus only.
- The PDFium line-end hyphen path (U+0002) is verified by this real PDF. A
  compact synthetic regression fixture for that specific PDFium heuristic was
  not found; simple reportlab line-end hyphen tests did not trigger the marker.
- PDF rendering was verified only in the Linux VM test process. Platform UI
  rendering and native application builds on Windows/macOS/Android/iOS remain
  unverified in this environment.
- Non-zero MediaBox/CropBox origins, page rotation, form XObjects and rotated
  text were verified with synthetic PDFs, not with a real UNEC file.

## Final compatibility assessment

For the supplied real UNEC PDF (`UNEC__1766473181.pdf`), the Dart/PDFium
implementation is **compatible with the original Python parser**: identical
question count (700), question text, order, answer options, image extraction
and association, reading order, question boundaries, item stream and
fingerprints, with a maximum coordinate deviation of 0.320 pt. PDFium page
rendering works for all 166 pages on Linux x64.

This is not a claim of universal PDF compatibility. Broader real-file coverage
(especially real files with non-zero boxes, rotated pages, other fonts/producers
or encryption) is still needed before treating the PDF compatibility gate as
complete for all possible UNEC documents.
