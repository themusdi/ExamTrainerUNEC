# Exam Trainer 3.0

Exam Trainer is a cross-platform desktop and mobile study application. It turns PDF files with
multiple-choice questions into a complete practice platform with six exam modes, revision lists,
bookmarks and notes, history, statistics and exports.

The distributed application is built with Flutter. You do **not** need Flutter, Dart, Python,
pip packages, PDFium or SQLite installed. Installers bundle the application, its native
libraries, fonts and licence notices.

> **Latest published release: `v3.0.0-rc1` prerelease.** Stable `v3.0.0` is **not published yet**.
> Signed release automation for all platforms is prepared, but it needs owner signing
> credentials and has not run. The published RC1 packages remain unsigned or test-signed. Use
> disposable test data and keep your own backups. See [Known limitations](docs/KNOWN_LIMITATIONS.md).

## Download and install

Download the file for your platform from the
[GitHub Releases page](https://github.com/themusdi/ExamTrainerUNEC/releases). Release assets are
listed with a `SHA256SUMS.txt` file.

| Platform | Package | How to start |
|---|---|---|
| Windows 10/11 x64 | `exam-trainer-3.0.0-rc1-windows-x64-setup.exe` | Run the installer, then open **Exam Trainer** from the Start Menu. |
| Linux x64 | `exam-trainer-3.0.0-rc1-linux-x86_64.AppImage` | Make it executable, then double-click or run it. Needs FUSE; otherwise use `--appimage-extract-and-run`. |
| Linux x64 (Debian/Ubuntu) | `exam-trainer_3.0.0-rc1_amd64.deb` | Install with `sudo apt install ./exam-trainer_3.0.0-rc1_amd64.deb`, then open **Exam Trainer** from the application menu. |
| macOS 12+ | `exam-trainer-3.0.0-rc1-macos.dmg` | Open the DMG and drag **Exam Trainer** to **Applications**. The testing build is unsigned and not notarized. |
| Android 8.0+ | `exam-trainer-3.0.0-rc1-android.apk` | Open the APK on the device or install with `adb install -r exam-trainer-3.0.0-rc1-android.apk`. |
| iOS (developer artifact) | `exam-trainer-3.0.0-rc1-ios-unsigned.zip` | **Not installable on a device.** It is an unsigned build artifact for inspection and signing preparation. |

Full instructions, checksum checks, update and uninstall details are in
[docs/INSTALL.md](docs/INSTALL.md). Build details are in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).
Security, signing, and release details are in [docs/SECURITY.md](docs/SECURITY.md),
[docs/SIGNING.md](docs/SIGNING.md), and [docs/RELEASE.md](docs/RELEASE.md).

## What the application does

- **PDF library:** import question-bank PDFs, keep categories, re-read or relocate files, and
  use the same data folder layout as earlier Exam Trainer versions.
- **Six exam modes:** Standard, Timed, Practice, Sequential, Endless and Survival.
- **Revision:** active mistakes, unanswered, marked and difficult questions.
- **Bookmarks and notes:** favourites, difficult markers and per-question notes.
- **History and statistics:** review finished exams, export history and view daily and
  per-PDF statistics.
- **Exports:** PDF report, CSV, JSON and clipboard text.
- **Safety:** SQLite database with numbered migrations and automatic backups before migrations;
  running-exam autosave and resume; removing a PDF from the library does not delete the file.
- **PDF format:** the original layout (question numbers such as `12.`, variants with `•` and
  `√`) is unchanged. A legacy PDF with only `•` options and no `√` is rejected with a clear
  error instead of an empty answer key. Additional layouts are detected from evidence: check
  marks, filled/empty circles or boxes, cross marks, letter labels with marks, and clearly
  separated columns. Unrecognised or ambiguous layouts show a clear error instead of a guessed
  answer key. Pictures and formulas are supported. Press **F1** in the application for the guide.
- **Updates:** a manual *Check for updates* action in Settings and an optional background check
  (once per day) compare the current version with stable GitHub Releases only. The app shows
  release notes and a download link only when the release asset matches the platform and
  architecture; otherwise it opens the release page. It never installs updates automatically.

## Your data

Exam Trainer stores your data in one per-user folder. Installers do not include or replace user
data:

| Platform | Data folder |
|---|---|
| Windows | `%APPDATA%\ExamTrainer` |
| macOS | `~/Library/Application Support/ExamTrainer` (or `~/.local/share/ExamTrainer` if only that exists) |
| Linux | `$XDG_DATA_HOME/ExamTrainer` or `~/.local/share/ExamTrainer` |
| Android/iOS | the app's private application-support folder, under `ExamTrainer` |

Updates keep this folder. Uninstalling the Windows installer does not remove it. Linux package
removal does not remove it. On macOS, deleting the app does not remove it. To delete your data,
remove that folder yourself after uninstalling. The `EXAM_TRAINER_DATA` environment variable can
override the folder; on desktop, an empty `portable.flag` file next to the executable stores data
in a `data` folder beside the executable.

## Important testing notes

- **Windows installer:** the published RC1 installer is unsigned, so Windows SmartScreen may
  show a warning. The installer and uninstaller never delete `%APPDATA%\ExamTrainer`. Future
  signed releases use Authenticode and verify the signer certificate fingerprint in CI.
- **Linux packages:** AppImage and `.deb` include PDFium, SQLite, the PDFium gate and notices.
  They require a normal GTK 3/X11 desktop; the `.deb` declares its system dependencies. Future
  releases sign `SHA256SUMS.txt` with GPG and provide build provenance.
- **macOS:** the published RC1 DMG is unsigned and not notarized. The release workflow now adds
  Developer ID signing, Hardened Runtime, notarization and stapling when Apple credentials are
  configured.
- **Android:** validation builds use an ephemeral test key. The signed release workflow builds
  APK and AAB with a production keystore and checks a pinned certificate fingerprint. Without
  owner credentials, no production-signed Android package is produced.
- **iOS:** the published RC1 zip is unsigned and cannot be installed through TestFlight or the
  App Store. The release workflow builds a signed IPA when owner Apple credentials are configured;
  upload to TestFlight/App Store Connect remains an owner action.
- No real UNEC exam PDF is redistributed. Use your own permitted PDFs or the synthetic sample in
  `flutter/test/fixtures/pdf/sample_40.pdf`.

## Platform status

| Platform | Installer/package built | Automated CI checks | Runtime/device verification |
|---|---|---|---|
| Windows x64 | Inno Setup `.exe` | Build, packaging, silent install/reinstall/uninstall, data preservation, installed app launch (CI runner) | CI runner launch verified; physical Windows desktop and clean-machine VC++ runtime still need manual checks |
| Linux x64 | AppImage and `.deb` | Build, package content/desktop-entry checks, extracted smoke, system-wide `.deb` install and launch, AppImage extract-and-run launch under Xvfb | CI runner launch verified; clean-distro GUI, Wayland, GPU and native file-picker checks remain limited |
| macOS Universal (`x86_64` + `arm64`) | `.dmg` | Build universal, every Mach-O slice check, DMG mount/content checks, framework/notice checks, copy-from-DMG launch smoke; signed release path adds codesign/notarization/stapling (not yet run with credentials) | CI runner launch verified; physical Mac manual review and signed/notarized run not done; published RC1 is Intel-only, unsigned and not notarized |
| Android 8.0+ | `.apk` (validation), `.apk` + `.aab` (signed release) | Build, native library/notice checks, certificate check, emulator Home -> Settings workflow and release APK install/launch; signed path pins certificate SHA-256 (not yet run with credentials) | Emulator verified in CI; physical device not tested |
| iOS 15+ | Unsigned `.zip` (validation), signed `.ipa` (release) | Unsigned build checks and simulator integration workflow (build, install, launch and Home -> Settings through the Flutter test runner); signed path verifies codesign/profile/team (not yet run with credentials) | Simulator integration workflow verified in CI; physical device and TestFlight/App Store upload are owner actions |

CI runner, emulator and simulator checks do not replace physical-device testing or a manual
clean-machine walkthrough on each operating system.

See [docs/KNOWN_LIMITATIONS.md](docs/KNOWN_LIMITATIONS.md) for the remaining owner actions and
stable-release criteria.

## Documentation

- [Installation guide](docs/INSTALL.md)
- [Known limitations](docs/KNOWN_LIMITATIONS.md)
- [Development and build guide](docs/DEVELOPMENT.md)
- [Security architecture and audit](docs/SECURITY.md)
- [Signing setup and credentials](docs/SIGNING.md)
- [Release, verification and recovery](docs/RELEASE.md)
- [Third-party notices](flutter/THIRD_PARTY_NOTICES.md)
- [Changelog](CHANGELOG.md)
- [License](LICENSE)

## License

The project is MIT licensed. Third-party components and fonts keep their own licenses; see
[flutter/THIRD_PARTY_NOTICES.md](flutter/THIRD_PARTY_NOTICES.md) and the bundled PDFium notices in
`flutter/third_party/pdfium/`.
