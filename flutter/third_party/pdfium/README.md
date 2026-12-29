# PDFium third-party notices

This directory contains the authoritative licence and notice texts for the PDFium binaries
shipped by Exam Trainer. The binaries are downloaded by the `pdfium_dart` build hook from
`bblanchon/pdfium-binaries`; the notices below were extracted unmodified from the exact release
archives used by the build.

## Exact distribution used

- Packaging project: `bblanchon/pdfium-binaries`
- Release tag: `chromium/8125`
- PDFium version: `PDFium 158.0.8125.0` (PDFium branch `chromium/8125`)
- Release URL: <https://github.com/bblanchon/pdfium-binaries/releases/tag/chromium%2F8125>
- Release commitish: `4bdb7acd45b39ef6a7fc2a5b4c83f0398e45c9a6`
- Build configuration (`args.gn.txt`): release shared library, `pdf_enable_v8 = false`,
  `pdf_enable_xfa = false`, `pdf_is_standalone = true`
- Pinned in the app by `pdfium_dart 0.4.5` (`pdfium_archive_integrity.dart`), which verifies the
  SHA-256 of every archive before use.

The archives used for the current Linux and Android builds are:

| Archive | SHA-256 |
|---|---|
| `pdfium-linux-x64.tgz` | `e1c3ce6e270cb5e0c20816b379ad9f2c1309972697c505f508de92bf5e7d6659` |
| `pdfium-android-arm.tgz` | `ac4ac5319ded88ba5d885747a6b2641e7f712c9797de0770465104abe4dbf7da` |
| `pdfium-android-arm64.tgz` | `0495e57163429937caaee1bdd9b07924a7098dbd51d1b97645d124e349f097b4` |
| `pdfium-android-x64.tgz` | `bd68707f29f2316c20f9d5c793b8731796a4a65408ac4d3c30bc606390354e41` |

Each archive contains a top-level `LICENSE` (the `pdfium-binaries` packaging MIT licence plus a
third-party notice pointer) and a `licenses/` directory. The files in `licenses/` were generated
by the upstream `steps/08-licenses.sh` of that project from the PDFium source tree at the exact
branch. Android archives add `catapult.txt`, `cpu_features.txt` and `libunwind.txt`. All copies
of shared files across the four archives are byte-identical.

## Files

- `LICENSE.pdfium-binaries.txt` - top-level `LICENSE` from the release archive (packaging
  licence).
- `VERSION.txt`, `args.gn.txt` - version and build configuration from the archive.
- `licenses/*` - all licence texts from the release archives (21 files, union of Linux x64 and
  Android arm/arm64/x64). Files are byte-for-byte copies; do not edit them.
- `manifest.json` - release metadata, archive SHA-256 values, per-platform file lists and the
  SHA-256 of every stored file.
- `../../assets/licenses/pdfium/` - the copies bundled as Flutter assets (the licence files plus
  `LICENSE.pdfium-binaries.txt`).

## Redistribution obligations

- PDFium is licensed under BSD-3-Clause (see `licenses/pdfium.txt`). Binary redistribution must
  reproduce the copyright notice, the list of conditions and the disclaimer in the documentation
  or other materials provided with the distribution.
- PDFium statically aggregates the components listed in `licenses/` under their own permissive
  licences (Apache-2.0, BSD-3-Clause, MIT, ICU, IJG, FTL and others). Their notices must travel
  with the binary distribution.
- `bblanchon/pdfium-binaries` packaging is MIT licensed (see
  `LICENSE.pdfium-binaries.txt`); its copyright and permission notice must be included.
- Exam Trainer includes these files in the repository and bundles them in every Flutter build
  under `assets/licenses/pdfium/`, which places them in `flutter_assets/assets/licenses/pdfium/`
  in the Linux, Android, Windows, macOS and iOS artifacts. Run
  `python3 tool/verify_pdfium_notices.py --all` from `flutter/` to verify the repository copies
  and any locally built artifacts.
- Legal sufficiency of this notice set for a public store release still needs human legal
  review. Do not replace these files with reconstructed text.

## Updating PDFium

1. Bump the release in `pdfium_dart` (if a newer `pdfium_dart` is adopted) and record the new
   release tag and archive SHA-256 values.
2. Download the Linux/Android/Windows/macOS/iOS archives that the build uses.
3. Replace `LICENSE.pdfium-binaries.txt`, `VERSION.txt`, `args.gn.txt` and `licenses/*` with the
   files from the new archives. Do not edit licence text.
4. Regenerate `manifest.json` and copy the files into `assets/licenses/pdfium/`.
5. Run `python3 tool/verify_pdfium_notices.py --all` and rebuild the artifacts.
