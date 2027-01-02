# Release, Verification and Recovery

This guide covers versioning, the signed release procedure, artifact verification, and recovery.
The existing `v3.0.0-rc1` release and tag are frozen and must not be modified.

## Versioning rules

- Format: `MAJOR.MINOR.PATCH+BUILD`. Current source version: `3.0.0+3` in
  `flutter/pubspec.yaml`. Display version: `3.0.0`.
- The build number is used as Android `versionCode` and Apple `CFBundleVersion`. It must never
  decrease or repeat. `v3.0.0-rc1` used build `2`; the next release uses `3` or higher.
- Release tags are `v<version>` (for example `v3.0.0` or `v3.0.1`). The tag version must equal
  the base version in `flutter/pubspec.yaml`.
- Use a new tag and a new build number for every release. Never move, delete, or reuse a published
  tag, and never overwrite an existing GitHub release or asset.
- `v3.0.0-rc1` and `v2.0.0-rc1` are historical and immutable.

## Workflows

| Workflow | Trigger | Purpose | Secrets |
|---|---|---|---|
| `flutter.yml` | PR, push to `main`, manual | Format, analyze, tests, unsigned/CI-test-signed builds and packaging checks | None |
| `main.yml` | PR, push to `main`, manual | Python reference tests and builds | None |
| `security.yml` | PR, push to `main`, weekly, manual | Gitleaks, OSV-Scanner, Bandit | None |
| `codeql.yml` | PR, push to `main`, weekly, manual | CodeQL Python analysis | None |
| `release.yml` | Version tag `v*` or manual existing-tag dispatch | Signed builds, verification, checksums, GPG, provenance, publish | `release` environment only |

## Signed release procedure (owner)

1. Ensure all normal CI checks are green on `main` for the commit to release.
2. Confirm `flutter/pubspec.yaml` has the intended version and a new build number (`>= 3`), update
   `CHANGELOG.md`, and merge through a pull request.
3. Configure the `release` environment with required reviewers and environment secrets from
   [SIGNING.md](SIGNING.md).
4. Create and push an annotated tag on the verified `main` commit, for example:
   ```sh
   git checkout main
   git pull --ff-only
   git tag -a v3.0.0 -m "Exam Trainer 3.0.0"
   git push origin v3.0.0
   ```
5. Approve the `release` environment deployment in GitHub Actions when prompted. Every build and
   signing job uses that environment.
6. Confirm the release workflow passes. It validates the tag/version/build number, refuses to
   continue if a release already exists, builds and verifies all platform artifacts, signs
   checksums, creates provenance attestations, and publishes the release last.
7. If a job fails before publishing, no GitHub release is created. Fix the cause, use a new build
   number or tag, and repeat. If a release is partially published, do not overwrite it; publish a
   new version.
8. For stable `v3.0.0`, publish only after explicit owner approval and after the owner actions in
   [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md) are complete. Never dispatch this workflow for
   `v3.0.0-rc1`; it will refuse because that release exists.

Local validation builds in `flutter.yml` use the label `3.0.0-ci` and must never be presented as
release artifacts.

## Release artifact names

Stable version `3.0.0` produces:

- `exam-trainer-3.0.0-windows-x64-setup.exe`
- `exam-trainer-3.0.0-linux-x86_64.AppImage`
- `exam-trainer_3.0.0_amd64.deb`
- `exam-trainer-3.0.0-macos-universal.dmg`
- `exam-trainer-3.0.0-android.apk`
- `exam-trainer-3.0.0-android.aab`
- `exam-trainer-3.0.0-ios.ipa`
- `SHA256SUMS.txt`, `SHA256SUMS.txt.asc`, `exam-trainer-release-signing-key.asc`

Prerelease versions include the suffix (for example `3.0.0-rc2`). The workflow derives names from
the validated tag version.

## Artifact verification

The release workflow verifies before publishing:

- native libraries, PDFium notices, and platform bundle contents;
- Linux package contents, system-wide `.deb` install and launch smoke under Xvfb;
- Windows Authenticode signatures (application, DLLs, installer, uninstaller), pinning the
  signer certificate SHA-256;
- macOS universal architecture (`x86_64` and `arm64` in every Mach-O), Developer ID signature,
  Hardened Runtime, notarization, stapling, and Gatekeeper assessment;
- Android APK and AAB signatures and signer certificate SHA-256 pin;
- iOS IPA signature, profile team, and distribution entitlements;
- `sha256sum --check SHA256SUMS.txt`;
- detached GPG signature in a clean keyring;
- build provenance attestations.

User verification commands are in [SIGNING.md](SIGNING.md#owner-verification-after-the-first-signed-release).
A build signature proves build integrity, not that every runtime flow has been tested on real
devices.

## Recovery and backup

### User data

- The app creates automatic database backups in the user's `backups/` folder before schema
  migrations. To restore, close the app, keep a copy of the current database, copy the chosen
  backup over `exam_trainer.db`, and reopen the app.
- Removing a PDF from the library hides it without deleting the original file. Re-adding the same
  file restores history by content fingerprint.
- Uninstallers and package removal preserve the data folder; users must delete it explicitly to
  remove all data.
- Before risky changes, users can copy the entire data folder while the app is closed.

### Signing material

- Back up the Android keystore and passwords offline in at least two secure locations. If the
  keystore is lost, installed Android users cannot update to a build with the same identity.
- Back up the Windows `.pfx`, Apple `.p12` files, API key, and GPG private key securely. Never
  store them in the repository or CI logs.
- If a key is exposed, revoke it with the issuing authority, rotate to a new key/certificate, and
  publish a new release. For Android, contact Google Play support about upload-key reset options;
  the app signing key itself cannot be changed for existing installs without store-managed key
  rotation.
- If a release asset is wrong, do not replace it silently. Publish a new build number and tag and
  state the problem in release notes.

### Release workflow failure

- Before publish: rerun after fixing, with a new build number if the tag was already consumed.
- After publish: preserve the existing release and assets; create a new tag/version with the
  fix. Never use asset overwrite tools.

## macOS startup delay investigation

The previously reported one-hour macOS startup delay was investigated from available CI logs.
Timestamps show queueing and cancellation rather than app startup:

- run `52569389962`: macOS job created `17:01:35Z`, started `17:06:39Z` (5 min 04 s queue);
- PR run `52560900657` attempt 1: macOS/iOS job created `16:25:37Z`, no steps ran, cancelled
  `16:40:39Z`; attempt 2 started `16:45:57Z`;
- release run `52534545742`: macOS job created `13:54:11Z`, started `13:54:23Z`; macOS build took
  about 4 min 01 s, DMG 16 s, publish 45 s.

The desktop startup path initializes local paths, SQLite, settings, and automatic backup, then
starts the UI. It performs no network calls; PDFium loads lazily. On iOS and Android, the
Superwall SDK starts network requests after configuration. No evidence of a one-hour application
startup delay was found. If it recurs on a real Mac, capture the startup timeline with Console or
Activity Monitor and the exact DMG/version before changing code.
