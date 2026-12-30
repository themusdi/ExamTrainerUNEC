# Production Signing Readiness Report - Exam Trainer 3.0.0

Phase 0 audit date: 2026-12-30. Scope: readiness only. No application code, release
assets, tags, or releases were changed. No credentials were requested, and no production
keys were generated.

## Overall verdict

**NOT READY for production signing or stable release.** The repository is in the expected
pre-release state: `v3.0.0-rc1` remains a prerelease, and no production signing identity
exists. The current `main` tree was inspected at commit
`df61e8155c4e1c09103dedd1deda8fa9d310ef43`.

The platform gaps are real, not documentation-only:

- Windows installer and executable are unsigned.
- macOS app is ad-hoc signed, not hardened, and the DMG is unsigned, not notarized, and not
  stapled.
- Android is test-signed with an ephemeral CI key because no signing secrets exist.
- iOS produces only an unsigned zip.
- Linux packages have checksums but no GPG signature and no provenance attestation.

The current GitHub security controls are also insufficient for signing secrets. Signing
must not start until the P0 items in `PRODUCTION_SIGNING_REQUIREMENTS.md` are complete.

## Current state summary

| Area | Observed state | Verdict |
|---|---|---|
| Repository | `main` at `df61e815...`; 0 GitHub repository secrets; no branch protection data or rulesets exposed; no protected signing environment | Red |
| Release | `v3.0.0-rc1`, release ID `502450679`, prerelease, 7 assets, tag unchanged; no stable release | Amber (correct prerelease state) |
| Windows | Inno Setup installer built; no `SignTool`, `SignedUninstaller=yes`, certificate, or timestamping; unsigned | Red |
| macOS | Ad-hoc signed app; no Developer ID, Hardened Runtime, DMG signing, notarization, or stapling | Red |
| Android | Production secret path exists in workflow, but 0 secrets configured; ephemeral test key used; no pinned fingerprint verification; APK only | Red |
| iOS | `--no-codesign` unsigned zip; no Distribution cert, profile, archive export, or App Store validation | Red |
| Linux | AppImage and `.deb` unsigned; `SHA256SUMS.txt` only; no GPG or attestation; rolling `appimagetool` download unverified | Red |
| Version update path | `3.0.0+2` equals RC1 build number; stable must increase it; RC1 test key cannot upgrade to production | Red |
| macOS startup delay | No CI launch of macOS app; code review does not explain one hour; real-Mac logs missing | Unknown/blocked |

### Release assets verified

The current `v3.0.0-rc1` artifacts are unchanged. The macOS DMG was downloaded during this
audit: 42,735,864 bytes, SHA-256
`1e7f8d32c0f06ba3ca2530deaeda6b3c0d2501ccf6d30278028550cef55a0e62`, matching the release
`SHA256SUMS.txt` and release asset digest. The release remains a prerelease with the
expected seven assets:

- `exam-trainer-3.0.0-rc1-windows-x64-setup.exe` (16,758,378 bytes)
- `exam-trainer-3.0.0-rc1-linux-x86_64.AppImage` (18,490,560 bytes)
- `exam-trainer_3.0.0-rc1_amd64.deb` (15,016,466 bytes)
- `exam-trainer-3.0.0-rc1-macos.dmg` (42,735,864 bytes)
- `exam-trainer-3.0.0-rc1-android.apk` (86,018,161 bytes)
- `exam-trainer-3.0.0-rc1-ios-unsigned.zip` (14,899,180 bytes)
- `SHA256SUMS.txt` (627 bytes)

## Key findings

### 1. No production signing material exists and no secret store is configured

- GitHub API reports 0 repository secrets.
- No Apple team ID, Developer ID, Distribution certificate, provisioning profile, or
  App Store Connect key exists in the repository or configuration.
- No Windows code-signing certificate or cloud-signing configuration exists.
- No Android production keystore exists; CI falls back to an ephemeral key.
- No Linux GPG key or attestation configuration exists.
- There is no dedicated signing, secret-handling, backup, or rotation policy.

### 2. Workflow security is not ready for signing secrets

Evidence from `.github/workflows/flutter.yml`:

- The workflow runs on `push`, `pull_request`, and `workflow_dispatch` (lines 3-13).
- Android signing secrets are referenced in the shared `build` job (lines 138-179), not in
  a protected release-only job. Fork PRs do not receive secrets by default, but
  same-repository PR branches and manual branch runs can. Signing secrets must never be
  available to PR workflows.
- The publish job has write permission `contents: write`, `actions: read` (lines 336-338),
  uses `github.token`, and is limited only by a branch condition
  `refs/heads/release/2.0.0-rc1` (line 333). `main` and release tags have no recorded
  protection.
- Android verification checks only that the certificate is not `CN=Android Debug`
  (lines 187-196); it does not compare a pinned certificate fingerprint.
- `SHA256SUMS.txt` is generated in the publish job (line 391) after artifacts are
  downloaded. There is no independent signature verification before checksums or before
  publishing.
- The publish job can edit and `--clobber` existing `v3.0.0-rc1` assets (lines 500-505).
  A stable release path must be separate and must not mutate historical prereleases.
- GitHub Actions are pinned to major tags, not commit SHAs; Linux packaging downloads the
  rolling AppImageKit `continuous` `appimagetool` without a checksum. Provenance is weak.
- No secret values were found in logs or artifacts in the current state; with 0 secrets
  configured there is nothing to leak yet. Future steps must keep temporary keys,
  certificates, and passphrases out of logs/artifacts and clean them on exit.

### 3. Platform credential requirements

The exact requirements, secret names, formats, commands, and owner actions are in
`PRODUCTION_SIGNING_REQUIREMENTS.md`. In summary:

- **Windows:** paid OV/EV Authenticode certificate or cloud signing; private key in
  hardware/HSM or cloud service; sign `exam_trainer.exe`, installer, and uninstaller;
  SHA-256 RFC 3161 timestamping; `signtool verify` and `Get-AuthenticodeSignature`.
- **macOS:** paid Apple Developer Program; Developer ID Application certificate; Hardened
  Runtime with existing sandbox/file entitlements; sign app and nested code; notarize and
  staple app; sign, notarize, and staple DMG; verify with `codesign`, `spctl`, and
  `stapler`. Confirm sandbox data path on a real Mac.
- **Android:** PKCS#12/JKS upload keystore with RSA 2048+ and long validity; existing
  secret names `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
  `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` plus pinned `ANDROID_CERT_SHA256`; increase
  `versionCode`; add AAB if distributing through Google Play; secure offline backups.
- **iOS:** Apple Distribution certificate, App Store provisioning profile, team ID, App
  Store Connect API key; archive/export signed IPA; validate/upload with Xcode Organizer,
  Transporter, or API-key upload; no installable build exists today.
- **Linux:** offline GPG release key and published fingerprint; sign artifacts and
  `SHA256SUMS.txt`; add GitHub build-provenance attestations; verify with `sha256sum`,
  `gpg --verify`, and `gh attestation verify`.

### 4. macOS one-hour startup delay: evidence and status

The reported one-hour delay is **unconfirmed**. There is no macOS launch log or timing
record in the repository, and CI never launches the macOS app. The packaging script only
creates, verifies, mounts, inspects, and detaches the DMG.

Separated evidence:

1. **CI runner queueing:** sampled queue times were 5 min 04 s (main run `52569389962`),
   12 s (release run `52534545742`), and a 15 min 02 s queue before PR #3 attempt 1
   macOS/iOS jobs were cancelled without running steps. Queueing can add minutes, but no
   one-hour queue was observed. CI queueing is not local app launch time.
2. **Build/package:** macOS Flutter build took 4 min 01 s in the release run; DMG packaging
   16 s; publish job 45 s. These are build timings, not startup.
3. **Download/extraction:** DMG is 41.0 MB (42,735,864 bytes), downloaded in 474 ms on this
   VM, with matching SHA-256. Extraction was not measured on macOS because this audit runs
   on Linux; local disk/network conditions still need measurement.
4. **Quarantine/Gatekeeper:** the DMG is unsigned and not notarized; app is ad-hoc signed.
   Gatekeeper checks apply, but a one-hour check is not normal documented behavior and no
   `spctl`/Console evidence exists. Do not disable Gatekeeper or remove quarantine as a
   workaround.
5. **PDFium:** initialization is lazy in PDF extraction/rendering paths, not in `main.dart`.
   It is excluded as the primary cause of first-launch delay before the home screen.
6. **Database:** `main.dart` awaits `AppDatabase.open`, settings load, legacy settings
   import, and `db.autoBackup()` before `runApp`. Local SQLite setup, WAL/DELETE checks, a
   15 s busy timeout, one-time `before-flutter` backup, or `VACUUM INTO` on an existing
   large/locked database can block startup and is the most plausible app-side source. A
   fresh empty database is small.
7. **Application startup:** no network client calls are visible in the startup path.
   Window setup uses `window_manager` and awaits ready-to-show; no heavy loop is evident.
   A real-Mac trace is still required.

**Conclusion:** the one-hour report cannot be attributed to CI queueing, build time,
PDFium, or obvious application startup work. Gatekeeper/environment behavior, extraction
on that Mac, or database state/disk contention remain possible. Run the real-Mac timing
and log procedure in `PRODUCTION_SIGNING_REQUIREMENTS.md` section 6 before stable release;
do not claim the delay is normal Gatekeeper behavior.

## What is ready now

- Current prerelease is correctly labeled, unchanged, and has verified checksums.
- Version/identity metadata is consistent enough to plan signing: product 3.0.0, build 2,
  Android/iOS/macOS bundle/app ID `com.examtrainer.examtrainer`, Windows AppId defined.
- Android secret names and Gradle env/`key.properties` support already exist.
- A clean user-facing release, checksum manifest, installer scripts, and artifact
  verification scripts exist.
- `.gitignore` covers common keystore/PFX/key files, and the current workflow has a
  read-only top-level token; these are good foundations to build on.

## Required decisions and next steps

### P0 - blocking production signing

1. Raise the build number above RC1 (for example `3.0.0+3`) and create a stable
   release/tag path separate from `release/2.0.0-rc1`; do not mutate `v3.0.0-rc1`.
2. Create a protected GitHub environment (`production-signing`) with reviewers and
   restricted deployment branches/tags. Move signing out of PR/manual branch paths.
   Protect `main` and stable tags; pin actions to SHAs.
3. Obtain Apple Developer Program membership, Developer ID Application and Apple
   Distribution certificates, App Store provisioning profile, and App Store Connect API
   key. Set the exact Apple secret names and store backups offline.
4. Obtain a Windows OV/EV code-signing certificate or cloud-signing access. Add
   `SignTool`/`SignedUninstaller=yes`, timestamping, and verification.
5. Create and back up the Android production keystore; set the four existing secrets and
   `ANDROID_CERT_SHA256`; raise versionCode; add the AAB path if using Google Play.
6. Create the Linux GPG key and publish its fingerprint; add GPG signing and provenance
   attestations; pin/verify third-party downloads.
7. Add independent signature verification before checksums and publishing. Signing must
   finish before `SHA256SUMS.txt`; the Linux manifest signature follows manifest creation.
8. Run the real-Mac startup timing/log procedure and resolve or document the cause without
   weakening Gatekeeper.

### P1 - remaining stable-release checks

- Clean-machine Windows install/update/uninstall and SmartScreen checks; verify or bundle
  the VC++ runtime.
- Physical Android/iOS device install, picker, save/share, and upgrade checks; document
  that RC1 test-signed APKs cannot upgrade to production.
- Clean-Mac drag-install, Gatekeeper acceptance, data path/sandbox, and backup/update
  checks.
- Clean supported Linux distribution check and user verification instructions.
- Update release notes and documentation with actual verification evidence before
  requesting stable approval.

## Release decision

**Do not start production signing or publish stable `v3.0.0` yet.** Complete the P0 owner
actions and workflow hardening first, then obtain explicit owner approval. No application
behavior, release assets, tags, or existing releases were changed during this audit.

Deliverables created:

- `PRODUCTION_SIGNING_REQUIREMENTS.md`
- `PRODUCTION_SIGNING_READINESS_REPORT.md`
