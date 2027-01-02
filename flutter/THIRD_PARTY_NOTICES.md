# Third-party notices and licence audit

This file lists the third-party components shipped in Exam Trainer 3.0.0+3 (Flutter). The
project itself is MIT licensed (root `LICENSE`).

## Runtime Dart/Flutter packages

Direct dependencies from `flutter/pubspec.yaml`:

| Package | Version | Licence | Copyright / notes |
|---|---|---|---|
| `flutter` (engine + framework) | 3.50.4 | BSD-3-Clause | The Flutter Authors |
| `material_ui` | 1.14.0 | BSD-3-Clause | The Flutter Authors |
| `cupertino_icons` | 1.0.9 | MIT | Vladimir Kharlampidi |
| `drift` | 2.36.0 | MIT | Simon Binder |
| `sqlite3` | 3.9.4 | MIT | Simon Binder (Dart package) |
| `path_provider` | 2.1.7 | BSD-3-Clause | The Flutter Authors |
| `path` | 1.9.1 | BSD-3-Clause | Dart project authors |
| `crypto` | 3.0.8 | BSD-3-Clause | Dart project authors |
| `pdfium_dart` | 0.4.5 | MIT | Takashi Kawasaki (@espresso3389) |
| `pdfium_flutter` | 0.4.4 | MIT | Takashi Kawasaki (@espresso3389) |
| `ffi` | 2.2.0 | BSD-3-Clause | Dart project authors |
| `pdf` | 3.14.0 | Apache-2.0 | DavBfr and contributors |
| `file_selector` | 1.1.0 | BSD-3-Clause | The Flutter Authors |
| `window_manager` | 0.5.1 | MIT | LiJianying |
| `screen_retriever` | 0.2.2 | MIT | LiJianying |
| `superwallkit_flutter` | 2.10.0 | MIT | Nest22 / Superwall |
| `app_links` | 7.2.2 | Apache-2.0 | Llfbandit and contributors |

Transitive runtime packages (for example `sqlparser`, `sqlite3` platform packages, `pdf`
dependencies, `file_selector_*` platform packages, `window_manager`/`screen_retriever` platform
packages, `xdg_directories`, `vector_math`, `characters`, `collection`, `xml`, `barcode`,
`bidi`, `image`, `qr`, `archive`, `crypto`, etc.) are resolved from `pubspec.lock`; their
licences are BSD-3-Clause, MIT, Apache-2.0 or similarly permissive licences. Development-only
packages (`flutter_test`, `integration_test`, `flutter_lints`, `drift_dev`, `build_runner`,
`test`) are not part of the shipped application.

Flutter automatically collects the licence texts of the Dart/Flutter packages used by the app
into `NOTICES.Z` in every build output (present in the inspected Linux bundle and Android APK).
No GPL/AGPL or unknown-copyleft runtime dependency was found.

## Native libraries

| Component | Licence | Notes |
|---|---|---|
| PDFium (`libpdfium.so` / PDFium XCFramework) | BSD-3-Clause (PDFium Authors) plus third-party licences | Prebuilt from `bblanchon/pdfium-binaries`, release `chromium/8125` (`PDFium 158.0.8125.0`). Authoritative notices are stored in `third_party/pdfium/` and bundled as assets (`assets/licenses/pdfium/`). See that directory's `README.md` and `manifest.json`. |
| `pdfium-binaries` packaging | MIT | Copyright 2014-2025 Benoit Blanchon |
| `libpdfrx_pdfium_gate.so` | MIT | Built from `pdfium_dart` |
| SQLite (`libsqlite3.so`) | Public domain | SQLite amalgamation, compiled through the `sqlite3` Dart native-assets hook |
| `file_selector_linux_plugin.so` / other platform plugins | BSD-3-Clause | The Flutter Authors |
| `libwindow_manager_plugin.so`, `libscreen_retriever_linux_plugin.so` | MIT | LiJianying |
| Flutter engine (`libflutter_linux_gtk.so`, `libflutter.so`, `flutter_linux_gtk`) | BSD-3-Clause | The Flutter Authors |
| Material Icons font (`MaterialIcons-Regular.otf`) | Apache-2.0 | Google / Flutter assets |

**PDFium notices (RB-01 fixed):** the exact release archives for `chromium/8125` contain a
`licenses/` directory generated upstream by `bblanchon/pdfium-binaries` from the PDFium source
at that branch. Those files are copied unmodified into `third_party/pdfium/licenses/`, together
with the packaging `LICENSE` (`LICENSE.pdfium-binaries.txt`), `VERSION.txt`, `args.gn.txt` and a
`manifest.json` with archive/file SHA-256 values. The 21 licence files cover PDFium (BSD-3-Clause
and Apache-2.0), FreeType, libjpeg-turbo, OpenJPEG, LCMS2, zlib, libpng, ICU, HarfBuzz,
Abseil, Highway, simdutf, dragonbox, fast_float, AGG, LLVM libc, and on Android catapult,
cpu_features and libunwind. They are bundled as Flutter assets under `assets/licenses/pdfium/`
(declared in `pubspec.yaml`) and therefore appear in `flutter_assets/assets/licenses/pdfium/` in
every Linux, Android, Windows, macOS and iOS build. Verify repository copies and built artifacts
with `python3 tool/verify_pdfium_notices.py --all` from `flutter/`; CI runs the same check for
each build target. Legal sufficiency for store release still requires human legal review.

## Fonts

All bundled fonts are SIL Open Font Licence 1.1 and their licence texts are shipped as assets
(`assets/fonts/OFL*.txt`):

| Font | Files | Copyright |
|---|---|---|
| Noto Sans | `NotoSans-Regular.ttf`, `NotoSans-Bold.ttf` | The Noto Project Authors |
| Noto Sans Symbols | `NotoSansSymbols-Regular.ttf` | The Noto Project Authors |
| Noto Sans Symbols 2 | `NotoSansSymbols2-Regular.ttf` | The Noto Project Authors |
| Noto Sans Math | `NotoSansMath-Regular.ttf` | The Noto Project Authors |
| Noto Emoji (monochrome) | `NotoEmoji-Regular.ttf` | Google LLC |

These fonts are bundled so that Azerbaijani glyphs, UI symbols (`✔ ✘ ⚑ ★ ✓ ▶ ⚠ √ ← → …`) and
the mode/bookmark emoji render without relying on system fonts. Their OFL notices are included
in the app bundle; the Flutter package `NOTICES.Z` does not cover bundled font files
automatically.

## Audit result

- No copyleft (GPL/AGPL/LGPL) runtime dependency or font was identified.
- Redistributable licences require attribution: ship the project `LICENSE`, `NOTICES.Z` from the
  Flutter build, `assets/fonts/OFL*.txt` and the PDFium/third-party notice bundle. The PDFium
  notice bundle is now included in the repository and in every build's Flutter assets.
- Attribution/additional obligations: retain the PDFium BSD-3-Clause copyright, conditions and
  disclaimer in binary distributions; retain each aggregated third-party notice; retain the
  `pdfium-binaries` MIT packaging notice. Do not edit the authoritative notice files.
- Open item before store publication: human legal review of the assembled notice set. No legal
  notice was invented or reconstructed; all files came unmodified from the pinned release
  archives.
