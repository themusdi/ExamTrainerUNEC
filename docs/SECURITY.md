# Security Architecture and Audit

This document describes the security model, the audit performed for the production-readiness
work, the issues fixed, and the remaining risks. Historical Phase 0 audit documents are kept in
[`docs/audit/`](audit/) as a baseline; this file and [SIGNING.md](SIGNING.md) are current.

## Scope and data flow

Exam Trainer is a local-first study application. The shipped Flutter application:

- reads PDF files selected by the user and stores parsed question caches in the user's data
  folder;
- stores the library, notes, history, settings, and exam snapshots in a local SQLite database;
- writes exports (PDF, CSV, JSON) only to paths chosen by the user or to the app's documents
  folder when a platform save dialog is unavailable;
- has no analytics, telemetry, advertising, remote logging, or cloud sync;
- performs outbound HTTPS requests only when the user checks for updates or for the
  once-per-day background update check: the request goes to the fixed public GitHub Releases
  endpoint `api.github.com/repos/themusdi/ExamTrainerUNEC/releases`, sends no account, token or
  personal data, and is ignored by the UI if it fails. Opening a download or release page uses
  the system browser through `url_launcher` and accepts only HTTPS links. PDF parsing, studying
  and exports never use the network;
- requests the Android `INTERNET` permission for the mobile Superwall SDK and the update
  checker; the app remains local-first and has no analytics, telemetry, advertising, remote
  logging, or cloud sync of its own. Debug/profile manifests retain the permission for Flutter
  tooling;
- keeps user data in the per-user folders documented in [INSTALL.md](INSTALL.md). Uninstallers
  and package removal do not delete user data.

The root Python application is a reference implementation and is not included in the shipped
Flutter installers.

## Security architecture

| Area | Controls |
|---|---|
| File handling | PDF import copies mobile-selected files into app-private storage by SHA-256 content name; parser caches use only a strictly validated 64-character hex SHA-256 digest; export fallback names are reduced to one safe path component and Windows reserved names are prefixed; JSON exports write a temporary file and rename it. |
| PDF parsing | The PDF header is checked before parsing; corrupt caches are ignored and rebuilt; PDFium is a pinned bundled native library; parse cache files are validated structurally before use. Format detection is local and evidence-based: it never guesses an answer key, and ambiguous or unsupported layouts raise a clear error. |
| Update checker | Fixed GitHub Releases endpoint with an 8-second timeout, a 2 MiB streaming response cap, strict SemVer filtering that ignores drafts and prereleases, strict desktop architecture matching, strict HTTPS release/asset URLs, no credentials or GitHub token, no automatic download or file replacement, and at most one automatic check per 24 hours. |
| CSV export | Text cells that begin with a formula trigger (`=`, `+`, `-`, `@`) or with leading tab/CR, including after leading spaces, are prefixed with an apostrophe in both the Flutter and Python exporters. |
| Database | All user values are parameterized; dynamic column names come from fixed allowlists (`database.py`) or the static `revision.SOURCES` table; databases use transactions, foreign keys, busy timeout, numbered migrations, and an automatic backup before migration. |
| Input and paths | Imported names are trimmed and length-limited in the data layer; save dialogs receive a sanitized suggested filename; open-folder actions pass path arguments as a list, without a shell. |
| Android | `allowBackup="false"` and `usesCleartextTraffic="false"`; release builds use the production keystore when configured; validation builds use an ephemeral CI-only test key, never the Android Debug key. |
| macOS | App Sandbox remains enabled; only user-selected read/write is granted; Hardened Runtime is enabled for release builds; release signing uses Developer ID Application, notarization, and stapling. |
| iOS | No signing secrets in the repository; release builds require an Apple Distribution certificate and provisioning profile; the exported IPA is checked for team, profile, and distribution entitlements. |
| CI/CD | Pull-request workflows use `contents: read`, have no signing secrets, and cannot publish releases. Signed release builds run only from tags or explicit tag dispatch under the protected `release` environment. All third-party actions are pinned to full commit SHAs. |
| Supply chain | Flutter dependencies are locked by `flutter/pubspec.lock`; Python direct dependencies are pinned; AppImageKit `appimagetool` is verified by SHA-256; Gitleaks and OSV-Scanner binaries are verified by SHA-256 in CI; release checksums are generated and independently verified; GPG signs checksums; build provenance attestations are created for public repositories. |
| Secrets | Signing secrets are read only in trusted release jobs, passed through environment variables, written to mode-600 temporary files, and deleted in `always()` cleanup steps. Never commit keys, keystores, certificates, profiles, or `.env` files. `.gitignore` covers common credential formats. |

## Audit tools and results (2026-12-30)

| Tool | Scope | Result before fixes | Result after fixes |
|---|---|---|---|
| Bandit 1.9.4 | Python reference code | 1 high, 5 medium, 18 low | 0 high, 0 medium, 18 low (accepted/documented below) |
| Semgrep (`p/security-audit`) | Python reference code and `flutter/lib` | 1 warning (SHA-1 fingerprint) | 0 findings |
| Gitleaks 8.30.1 | Working tree and full git history (20 commits) | No leaks | No leaks |
| OSV-Scanner v2.8.1 | `requirements.txt`, `flutter/pubspec.lock` | Pillow 10.1: 84 advisories; Flutter lock: 0 | Pillow 13.0.0: 1 explicitly ignored unfixed advisory; Flutter lock: 0 |
| Trivy 0.77.0 | Flutter `pubspec.lock` and repository config/secrets | 0 vulnerabilities/secrets/misconfigurations in scanned lockfile | Same |
| GitHub CodeQL | Python code (`codeql.yml`) | Not configured | Configured for push, PR, weekly schedule |
| Dependabot | Actions, pip, pub | Not configured | Configured weekly with grouped minor/patch updates |
| CI security workflow | Gitleaks, OSV-Scanner, Bandit | Not configured | Configured on push, PR, weekly schedule |

### Fixed issues

1. **CSV formula injection (medium).** History and statistics CSV exports wrote PDF names and
   other text directly. Cells that start with a spreadsheet formula trigger are now prefixed
   with `'` in `export.py` and `flutter/lib/services/export/csv_exporter.dart`. Numeric cells are
   unchanged. Covered by Python and Dart tests; existing fixture byte-parity tests still pass.
2. **Parse-cache path traversal (medium).** `pdf_parser._cache_path` and Flutter
   `parseCachePath` joined an unvalidated SHA-256 string from a database row. Both now require a
   64-character hexadecimal digest; an invalid stored digest is ignored and the file is rehashed
   in the Flutter worker. Covered by tests for traversal and invalid digests.
3. **Export filename traversal (medium).** The Flutter save fallback joined the suggested name
   directly. `FileSaveService.sanitizeSuggestedName` now extracts one safe component, removes
   control and Windows-forbidden characters, strips leading dots and trailing dots/spaces, and
   prefixes reserved device names. Used for both the dialog and the fallback path. Covered by tests.
4. **Weak-hash finding (high tool severity, non-security use).** The parser question fingerprint
   uses SHA-1 for stable identity across Python and Flutter. It is not a security boundary, so
   Python now passes `usedforsecurity=False` and the Semgrep finding is annotated with the reason.
   Changing the algorithm would break existing saved question state across versions.
5. **SQL string-construction findings (medium, false positives).** Bandit flagged dynamic SQL in
   `database.py` and `revision.py`. Column names are restricted by fixed allowlists or static
   `SOURCES` definitions, and all values remain bound parameters. Comments and `# nosec B608`
   annotations now document that reasoning; no user input reaches identifier positions.
6. **Vulnerable Pillow minimum (high).** `Pillow>=10.1` allowed vulnerable releases (84 OSV
   advisories). Runtime dependencies are pinned in `requirements.txt`, including
   `Pillow==13.0.0`, which resolves every advisory with an available fix.
7. **Unverified AppImage tool download (medium).** `build_linux_packages.sh` downloaded the
   moving AppImageKit `continuous` asset. It now verifies a pinned SHA-256 and fails closed if the
   asset changes.
8. **PR secret exposure and release overwrite.** The old workflow passed Android secrets to
   pull-request builds and could refresh an existing prerelease with `--clobber`. Validation and
   signed release workflows are now separate; PR builds have no secrets and cannot publish; the
   release workflow refuses to run if the GitHub release already exists.
9. **Unpinned third-party actions and broad workflow behavior.** All actions are pinned to full
   commit SHAs, permissions are minimal, concurrency is bounded, and Job timeouts are set.
10. **Android backup/cleartext defaults.** Backup and cleartext traffic are explicitly disabled
    in the main manifest.
11. **macOS Hardened Runtime.** Enabled in the Runner release configuration and applied during
    Developer ID signing.
12. **Deprecated iOS signing identity.** Project-level iOS identity changed from
    `iPhone Developer` to `Apple Development`; release archives use manual Apple Distribution
    signing.

## Accepted low-severity findings and residual risks

- **Python reference GUI process launch (Bandit low).** `ui/settings_screen.py` opens the data
  folder with `os.startfile` (Windows) or `subprocess.Popen(['open'|'xdg-open', path])` (no
  shell). The path is the app's own data folder, not remote input. General exception handlers and
  a theme `try/except pass` also remain as low-severity informational findings. This Python app
  is not shipped in installers.
- **Pillow advisory without a fix (GHSA-rr9w-vmjp-9cg9).** All current Pillow releases, including
  13.0.0, are affected by an `ImageMath` integer divide/modulo crash with crafted `INT32_MIN`
  operands. Exam Trainer does not call `ImageMath` divide or modulo. The advisory is ignored in
  `osv-scanner.toml` with its rationale and should be removed once a fixed Pillow is released.
- **Python dependency locking depth.** Direct Python dependencies are exact-pinned, but their
  transitive dependencies are resolved at install time. The Flutter application is the shipped
  product and is fully locked by `pubspec.lock`. Add a hash-locked Python lockfile if the
  reference app is ever distributed.
- **External signing credentials and signed-release execution.** Windows, Apple, Android
  production, and Linux GPG credentials are not present in this repository or environment.
  The signed release workflow has not executed with real credentials. No signature is fabricated,
  and `v3.0.0-rc1` remains unchanged and unsigned/test-signed as originally published.
- **Platform runtime verification.** CI runs desktop install/launch smokes and Android/iOS
  emulator/simulator workflows on free runners, but physical Android/iOS devices, manual
  clean-machine Windows/macOS GUI behavior, store review, and the
  broader real PDF corpus still need owner testing. See [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md).
- **macOS one-hour delay report.** Available CI timestamps show queueing and a cancelled
  pull-request job (a macOS job waited about 5 minutes in queue; another sat 15 minutes without
  steps before cancellation), while actual macOS build steps took about 4 minutes. The desktop
  startup path performs no network calls and PDFium loads lazily. On iOS and Android the
  Superwall SDK contacts Superwall after configuration. No evidence of a one-hour application
  startup delay was found; a real Mac trace is still needed if it recurs.

## Security testing commands

```sh
# Python reference tests
python -m unittest discover -s tests -v

# Local scans (install the tools yourself or use the security workflow)
bandit -q -r . -x ./flutter,./.venv,./build,./dist,./RC1_ANDROID_QA -ll -f txt
semgrep scan --config p/security-audit --metrics=off --exclude flutter --exclude .venv
gitleaks detect --source . --redact
osv-scanner scan source --lockfile requirements.txt --lockfile flutter/pubspec.lock --config osv-scanner.toml
trivy fs --scanners vuln,secret,misconfig .
```

In CI, `security.yml` runs Gitleaks, OSV-Scanner, and Bandit; `codeql.yml` runs CodeQL for
Python; Dependabot opens weekly update pull requests. Pull requests never receive signing
credentials.
