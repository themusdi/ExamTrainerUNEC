# Update Checker Report

Date: 2026-12-31

## Summary

Added a cross-platform update checker for Windows, Linux, macOS, Android and iOS. It reads
public stable releases from `https://api.github.com/repos/themusdi/ExamTrainerUNEC/releases`
with no token, no account and no credential requirement. It never downloads, installs or
replaces files.

Files:

- `flutter/lib/services/update_service.dart` – version parsing/comparison, platform and
  architecture detection, GitHub response parsing, asset selection, timeouts and error
  handling.
- `flutter/lib/app/app_state.dart`, `flutter/lib/main.dart` – non-blocking startup check.
- `flutter/lib/controllers/settings_controller.dart`, `flutter/lib/ui/screens/settings_screen.dart`,
  `flutter/lib/ui/strings.dart` – Settings “Updates” card with current version, manual
  **Check for updates**, status, available version, release notes and download link.
- `flutter/pubspec.yaml` / `pubspec.lock` – `url_launcher` for opening download links in
  the system browser/store; generated plugin registrants updated for Linux/macOS/Windows.
- `flutter/test/services/update_service_test.dart` – 19 unit tests.
- `flutter/test/ui/m9_settings_test.dart` – widget test for the Settings action and link.

## Behaviour

- **Version source:** `AppConfig.appVersion` (`3.0.0`, aligned with `pubspec.yaml` and
  `config.py`). Compared using semantic versioning including prerelease precedence;
  build metadata is ignored.
- **Stable only:** entries with `draft: true` or `prerelease: true` are ignored. Tags with
  a prerelease suffix are also ignored even if the release flag is wrong, so
  `v3.0.0-rc1` can never be offered as a stable update.
- **Check frequency:** automatic check runs at most once per 24 hours; the last attempt time
  is stored under the settings key `update_last_check`. Manual checks always run.
- **Startup:** `main.dart` starts the check after `runApp` with `unawaited`; all errors are
  swallowed. Startup and routing never wait for the network.
- **Offline/rate limit/timeout:** 8-second timeout, 2 MiB response cap; HTTP 403/429 with
  rate-limit exhaustion shows “GitHub rate limit reached”; `SocketException` shows “No
  internet connection”; timeouts, other HTTP errors and malformed JSON show friendly
  messages. The background check stays silent. No crash path throws to the UI.
- **No automatic install:** no file is downloaded or executed by the app. The link opens
  the platform browser/store for the user.

## Platform behaviour

| Platform | Architecture used | Asset chosen | Fallback / note |
|---|---|---|---|
| Windows | `x64` / `arm64` / `ia32` | `.exe` release asset containing `windows`, matching arch token (`x64` → `x64`/`x86_64`/`amd64`) | Release page if no matching asset. Arch-neutral names are accepted. |
| Linux | `x64` / `arm64` | Prefer `.AppImage` with matching arch (`x86_64`/`amd64` for x64); then `.deb` for x64 only | Release page for arm64 or if no asset matches. ARM Linux never receives an amd64 `.deb`. |
| macOS | `x64` / `arm64` | `.dmg`; exact arch token preferred, arch-neutral DMG accepted | Release page if only a different-arch token exists. |
| Android | any | `.apk` (direct download link) | Release page if no APK is attached. The `.aab` is never offered for sideloading. Hint says the APK is installed manually; no automatic install. |
| iOS | any | **none** | Always opens the release page; hint explains App Store/TestFlight distribution and that an IPA cannot be installed directly. |

Asset download URLs and release pages are opened only when the URL is HTTPS.

## Settings UI

- Shows the current version and a short privacy note (GitHub Releases only, no account or
  token, no automatic install).
- **Check for updates** button is disabled while checking and works on all platforms.
- On completion shows: whether an update is available, available version, release notes
  (scrollable selectable text when present), platform-specific hint and an
  **Open download page** button.
- If opening the link fails, an info dialog shows the URL so the user can copy it.

## Tests

`flutter/test/services/update_service_test.dart` covers:

- semantic-version parsing/comparison (`v` prefix, build metadata, prerelease ordering);
- ignoring drafts and prereleases including `v3.0.0-rc1`;
- stable update detection with notes and asset;
- per-platform asset selection, architecture mismatch rejection and arch-neutral fallback;
- Linux AppImage → `.deb` fallback and ARM `.deb` rejection;
- iOS release-page-only behaviour and hint;
- missing asset fallback;
- no stable release;
- 24-hour interval vs manual check;
- rate limit, offline, timeout, malformed JSON and invalid response shapes;
- malformed asset/release entries;
- HTTPS-only URL opening.

`flutter/test/ui/m9_settings_test.dart` verifies the Settings card, manual check, release
notes, download button and opened URL with a fake GitHub response.

## Security and privacy

No GitHub token, credentials, user identifiers or device identifiers are sent. The request
has a fixed host/path and a descriptive `User-Agent`. `docs/SECURITY.md` was updated for
the new outbound request and Android `INTERNET` use.
