# Update Checker Report

Date: 2026-12-31 (final validation follow-up)

## Summary

The cross-platform update checker reads public stable releases from
`https://api.github.com/repos/themusdi/ExamTrainerUNEC/releases` (`per_page=100`) with no
token or account. It never downloads, installs or replaces files. A manual **Check for
updates** action is in Settings; an automatic check runs after startup at most once per
24 hours and never blocks the UI.

Files:

- `flutter/lib/services/update_service.dart` — SemVer parsing/comparison, platform and
  architecture detection, GitHub response parsing, asset selection, bounded HTTP fetch,
  timeouts and error handling.
- `flutter/lib/app/app_state.dart`, `flutter/lib/main.dart` — non-blocking startup check.
- `flutter/lib/controllers/settings_controller.dart`,
  `flutter/lib/ui/screens/settings_screen.dart`, `flutter/lib/ui/strings.dart` — Settings
  Updates card.
- `flutter/pubspec.yaml` / `pubspec.lock` — `url_launcher`; generated plugin registrants.
- `flutter/test/services/update_service_test.dart` — 27 unit/HTTP tests.
- `flutter/test/ui/m9_settings_test.dart` — widget test for the Settings action and link.

## Validation and hardening changes

- **SemVer:** strict SemVer 2.0.0 syntax (no leading zeros, no empty or invalid identifiers,
  valid build metadata). Full prerelease precedence chain is tested (`alpha < alpha.1 <
  alpha.beta < beta < beta.2 < beta.11 < rc.1 < release`); numeric identifiers sort below
  alphanumeric ones. Build metadata is validated and ignored in comparisons.
- **Stable only:** entries with `draft: true` or `prerelease: true` are ignored. Tags with a
  prerelease suffix are ignored even if the release flag is wrong, so `v3.0.0-rc1` is never
  offered.
- **HTTPS only:** release pages and asset download URLs must be HTTPS; a non-HTTPS release
  is skipped and a non-HTTPS asset is ignored. Opening a link still requires HTTPS.
- **Response limit:** the GitHub response is read as bytes and stopped at 2 MiB
  (`maxUpdateResponseBytes`); invalid UTF-8 and oversized bodies show a friendly error. The
  full body is never buffered beyond the cap.
- **HTTP errors:** local HTTP tests cover 200, 403 with `x-ratelimit-remaining: 0`, 429,
  403 with `retry-after`, plain 403, 404, 500, oversize body and invalid UTF-8. Rate-limit
  flags and messages are set for primary and secondary limits.
- **No throw path:** damaged last-check settings cannot block a check; settings write errors
  are ignored; all fetch/parse/network exceptions become an `UpdateCheckResult` error.
- **Strict architecture matching:** a desktop asset must name the current architecture;
  arch-neutral desktop files are no longer assumed to fit. `x86` is not treated as
  `x86_64`. Android accepts an arch-neutral fat APK (it contains arm64-v8a, armeabi-v7a and
  x86_64) and never offers the AAB. iOS always gets the release page.
- **macOS release naming and universal build:** the release DMG is named
  `exam-trainer-<version>-macos-universal.dmg`. The packaging script detects the slices in the
  main binary and `tool/verify_macos_archs.sh` checks that every Mach-O in the app contains both
  `x86_64` and `arm64`; the release workflow requires this before signing. The update checker
  treats an explicit `universal` token as compatible with x64 and arm64 only. It does not match
  ia32, armv7 or unknown architectures, and an arch-neutral name without a token is still
  rejected for macOS.

## Behaviour by platform

| Platform | Architecture | Asset chosen | Fallback |
|---|---|---|---|
| Windows | `x64` / `arm64` / `ia32` | `.exe` containing `windows` and the matching arch token (`x64`/`x86_64`/`amd64`, `arm64`/`aarch64`, `x86`/`ia32`/`win32`) | Release page if none matches |
| Linux | `x64` / `arm64` | Matching `.AppImage`; x64 may fall back to an `amd64` `.deb` | Release page; ARM never gets amd64 `.deb` |
| macOS | `x64` / `arm64` | `.dmg` with matching arch token (`x64`/`arm64`) or explicit `universal` (covers x86_64 + arm64) | Release page; no neutral DMG assumption |
| Android | any | Matching `.apk`, or arch-neutral fat `.apk` | Release page if no APK; `.aab` never offered |
| iOS | any | None | Release page + App Store/TestFlight guidance; never an IPA |

No automatic installation or file replacement exists on any platform.

## Network and interval behaviour

- Fixed HTTPS endpoint with a descriptive `User-Agent`; 8-second timeout and connection
  timeout; 2 MiB cap; no GitHub token, credentials, user identifiers or device identifiers.
- Automatic check runs after `runApp` with `unawaited`; all failures are contained. Last
  attempt time is stored under `update_last_check`; automatic checks skip within 24 hours,
  manual checks always run.
- Offline, timeout, rate limit, 404, other HTTP errors, malformed JSON and invalid shapes
  show a friendly message on manual checks and do not crash or block the app in the
  background.

## Tests

`flutter/test/services/update_service_test.dart` (27 tests) covers SemVer valid/invalid and
precedence, draft/prerelease exclusion, stable update with notes, missing asset, wrong
architecture for Windows/Linux/macOS/Android, Apple Silicon vs Intel, universal macOS DMG
selection and non-match on unsupported architectures, Linux x64 vs arm64
and AppImage→deb fallback, Android fat APK and AAB exclusion, iOS release-page-only,
unknown architecture, non-HTTPS filtering, 24-hour interval vs manual, timeout, offline,
malformed JSON and response shapes, local HTTP 403/429/retry-after/404/500/oversize/bad
UTF-8, and HTTPS-only URL opening.

`flutter/test/ui/m9_settings_test.dart` verifies the Settings card, manual check, release
notes, download button and opened URL with a fake response.
