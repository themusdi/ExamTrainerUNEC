# RC1 GitHub Deployment and Public Testing Report

Date: 2026-12-28
Repository: `themusdi/ExamTrainerUNEC`
Scope: RC1 GitHub deployment, CI verification and public test prerelease.

This report records only results confirmed by GitHub. It does not claim runtime or device
verification for platforms that were only built and packaging-checked in CI.

## 1. Result summary

- **Branch:** `release/2.0.0-rc1`
- **Build and release commit:** `fe100374506bcd29237d0f4492b4dd9338bf5a68`
- **Push:** fast-forward push to `origin/release/2.0.0-rc1`; no force push was used.
- **`main`:** unchanged at `73102907273d02eaa23c4d04c2a0e9c9c8fdd290`.
- **GitHub Actions:** run
  [`52294000695`](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52294000695),
  attempt 2, completed **success**. The test job and all five platform build jobs passed,
  including artifact, native library, bundled notice and Android certificate checks.
- **Prerelease:** [`v2.0.0-rc1`](https://github.com/themusdi/ExamTrainerUNEC/releases/tag/v2.0.0-rc1)
  published as a **prerelease** (not a draft, not latest stable), release id `500876143`.
- **Tag target:** `v2.0.0-rc1` points to commit `fe100374506bcd29237d0f4492b4dd9338bf5a68`.
- **Stable `v2.0.0`:** not released.
- **Public assets:** Linux x64 test bundle, Android test APK and `SHA256SUMS.txt` only.
  Windows, macOS and iOS binaries were built and checked in CI but are not published.

## 2. Commit and workflow history

Commits on `release/2.0.0-rc1` for this deployment:

| Commit | Purpose |
|---|---|
| `caa0c6e` | Initial RC1 migration, workflows and public test package commit. |
| `3efc45f` | Anchor Python `data/`, `build/`, `dist/` ignore rules to the repository root so `flutter/lib/data/` and `flutter/test/data/` are tracked. |
| `f92a9bd` | Prefix upload-artifact paths with `flutter/`; mark bundled PDFium licence files non-text so Windows checkout keeps manifest SHA-256 bytes; handle macOS `Contents/` in the artifact verifier. |
| `fe10037` | Check `FlutterMacOS.framework` for macOS artifacts (iOS keeps `Flutter.framework`); tidy release-note wrapping. |

CI runs before the final success:

1. [Run `52286197736`](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52286197736):
   failed in `Analyze` because the root `data/` ignore rule excluded the Flutter data layer.
2. [Run `52288283452`](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52288283452):
   test job passed; Windows notice check and Linux/Android artifact uploads failed; macOS
   verifier failed on the `Contents/` path. macOS/iOS builds themselves succeeded.
3. [Run `52290540063`](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52290540063):
   test, Linux, Windows, Android and iOS passed; macOS failed only on the expected framework
   name in the verifier.
4. Run [`52294000695`](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52294000695):
   attempt 1 passed test, Linux, Windows and Android, but the queued iOS/macOS jobs were
   cancelled by GitHub after waiting for macOS runner capacity. A rerun of the failed/cancelled
   jobs (attempt 2) passed iOS, macOS and the release job.

## 3. Final GitHub Actions run results

Run: [`52294000695`](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52294000695), attempt 2.
Overall conclusion: **success**.

| Job | Result | Link |
|---|---|---|
| analyze, Flutter tests and Python reference tests | success | [job 161736890504](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52294000695/job/161736890504) |
| build (linux) | success | [job 161736871233](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52294000695/job/161736871233) |
| build (windows) | success | [job 161736891571](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52294000695/job/161736891571) |
| build (macos) | success | [job 161736817961](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52294000695/job/161736817961) |
| build (ios) | success | [job 161736818649](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52294000695/job/161736818649) |
| build (android) | success | [job 161736820394](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52294000695/job/161736820394) |
| publish RC1 GitHub prerelease | success | [job 161742175014](https://github.com/themusdi/ExamTrainerUNEC/actions/runs/52294000695/job/161742175014) |

Checks completed in the successful run:

- Flutter format check, `flutter analyze`, Python reference tests and Flutter tests.
- Release builds for Linux x64, Windows x64, macOS, iOS (`--no-codesign`) and Android.
- Android APK certificate check: not the Android Debug certificate; CI generated an ephemeral
  test key because no production keystore secrets are configured.
- Artifact, native library and bundled PDFium notice checks for all five build targets.
- Artifact uploads for all five targets; prerelease packaging and creation succeeded.

Test-suite note: the real UNEC PDF and its reference fixture are not in the public branch, so
the private-fixture baseline test skips in public CI. Local verification with the private
fixture present passed the full Flutter suite (629 tests). Python reference tests pass in CI
(39 tests locally on the clean tree).

## 4. Published prerelease assets and checksums

Prerelease: <https://github.com/themusdi/ExamTrainerUNEC/releases/tag/v2.0.0-rc1>
Published: `2026-12-28T12:55:46Z`
Release id: `500876143`; `prerelease: true`; `draft: false`.

All three assets were downloaded locally from the GitHub release and checked with
`sha256sum -c SHA256SUMS.txt`: **both payload files report `OK`**.

| Asset | Size (bytes) | SHA-256 |
|---|---:|---|
| `exam-trainer-linux-x64-2.0.0-rc1.tar.gz` | 18,187,304 | `746d1642fa5246c2d8e98b8ff2246c8c61c23e2aac7b2fddf28444b5d0ebd09c` |
| `exam-trainer-android-2.0.0-rc1.apk` | 86,018,161 | `2f6d688680cde443f362bd473f0dbd4c1483842d73268e1ba5f16b788f04fd9e` |
| `SHA256SUMS.txt` | 207 | `ebb4d5d684933d8d7e1a0987f04bc0269bc513b9bffb295999f8947498d1f5cd` |

`SHA256SUMS.txt` contents:

```text
746d1642fa5246c2d8e98b8ff2246c8c61c23e2aac7b2fddf28444b5d0ebd09c  exam-trainer-linux-x64-2.0.0-rc1.tar.gz
2f6d688680cde443f362bd473f0dbd4c1483842d73268e1ba5f16b788f04fd9e  exam-trainer-android-2.0.0-rc1.apk
```

The GitHub API asset digests match these SHA-256 values. The Linux archive contains
`exam_trainer`, `lib/` (including `libpdfium.so`, `libsqlite3.so` and
`libpdfrx_pdfium_gate.so`) and `data/` with the Flutter assets and notices.

Android signing note: the published APK is a **test-signed** build using an ephemeral CI key
(`CN=Exam Trainer CI Test Key, O=Exam Trainer`, per the workflow's warning and successful
certificate check). It is not debug-signed and not production-signed. It cannot be published
to a store or upgraded in place by a production-signed build. The test key is not saved in the
repository or artifact. An independent local `apksigner` check was not run because `apksigner`
was not available in this workspace; the CI certificate step succeeded.

## 5. Pre-push audit and privacy

- No signing keys, passwords, keystores, APKs, `.env` files, personal data or production
  credentials were committed to `release/2.0.0-rc1`.
- The confidential real UNEC exam PDF and its derived reference dump are **not** in the public
  branch or release. Local copies were kept out of git and ignored.
- Local QA artifacts (`RC1_ANDROID_QA/`, screenshots) are ignored and not committed.
- Synthetic database fixtures required by tests remain tracked; they contain synthetic data.
- PDFium licence notices and manifests are included in the repository and verified in built
  artifacts for all five platforms.
- `main` was neither modified nor overwritten.

## 6. Remaining blockers (not resolved by CI passing)

CI passing proves compilation, packaging and automated checks. It does **not** resolve:

- **Real UNEC PDF corpus:** only one real UNEC PDF baseline was available; additional real
  UNEC PDFs are still required for parser/rendering compatibility validation.
- **Physical Android device testing:** not performed. The APK is ready for manual testing with
  `ANDROID_MANUAL_QA.md`.
- **Production Android signing:** no production keystore, AAB or store metadata. Production
  upgrade path is untested.
- **Windows, macOS and iOS runtime verification:** these builds passed CI build/packaging
  checks, but were not launched on real machines/devices and are not published as binaries.
  Apple notarization and Windows Authenticode signing are not done.
- **Linux runtime coverage:** CI built and packaged the bundle; the earlier local GUI run
  verified core screens under Xvfb/Openbox/software GL. Native desktop file pickers, normal
  GPU/Wayland desktops, clean older Linux distributions and installer formats
  (`.deb`/Flatpak/AppImage) remain unverified. The bundle needs glibc 2.34+ and GTK 3/X11.
- **PDF export:** device save/viewer checks, exotic glyphs and exact page-break parity are not
  verified; pixel parity with the Python exporter is not claimed.
- **Data migration on real devices and power-loss recovery** remain to be tested.
- **Legal review:** PDFium licence engineering checks pass; external legal review is still
  recommended if required by the owner.

## 7. Next steps to stable `v2.0.0`

1. Perform owner-led manual QA using the published RC1 assets and the QA checklist/Android guide.
2. Test the APK on at least one disposable physical Android device and record results and
   issues.
3. Run the Linux bundle on a clean supported desktop; record native picker and package-format
   gaps.
4. Collect additional real UNEC PDFs with permission and run parser/baseline checks.
5. Configure production Android keystore secrets in GitHub Actions and produce a production-
   signed AAB/APK; verify upgrade from RC1 test builds is not claimed.
6. Add real Windows/macOS/iOS runtime testing and, before distributing binaries, code signing,
   notarization and installers.
7. Resolve or explicitly accept the remaining blockers in `RELEASE_BLOCKERS.md`, then bump to
   `2.0.0`, create the stable tag and publish the stable release outside this RC1 scope.

## 8. Report scope note

This report was added after the `v2.0.0-rc1` prerelease was published. The prerelease tag and
assets remain bound to build commit `fe100374506bcd29237d0f4492b4dd9338bf5a68`; any later
documentation-only commit on the branch does not change the published assets or tag.
