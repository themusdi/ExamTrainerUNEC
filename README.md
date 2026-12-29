# Exam Trainer 3.0

Exam Trainer is a cross-platform desktop and mobile study application. It turns PDF files with
multiple-choice questions into a complete practice platform with six exam modes, revision lists,
bookmarks and notes, history, statistics and exports.

The distributed application is built with Flutter. You do **not** need Flutter, Dart, Python,
pip packages, PDFium or SQLite installed. Installers bundle the application, its native
libraries, fonts and licence notices.

> **Current testing release: `v3.0.0-rc1` prerelease.** Installers are for public testing, not
> a stable release. Some packages are unsigned or test-signed. Use disposable test data and keep
> your own backups. See [Known limitations](docs/KNOWN_LIMITATIONS.md).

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
| Android 7.0+ | `exam-trainer-3.0.0-rc1-android.apk` | Open the APK on the device or install with `adb install -r exam-trainer-3.0.0-rc1-android.apk`. |
| iOS (developer artifact) | `exam-trainer-3.0.0-rc1-ios-unsigned.zip` | **Not installable on a device.** It is an unsigned build artifact for inspection and signing preparation. |

Full instructions, checksum checks, update and uninstall details are in
[docs/INSTALL.md](docs/INSTALL.md). Release signing requirements are in
[docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md).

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
- **PDF format:** each question starts with its number; variants start with `•` (wrong) or `√`
  (correct). Pictures and formulas are supported. Press **F1** in the application for the guide.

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

- **Windows installer:** unsigned, so Windows SmartScreen may show a warning. The installer and
  uninstaller never delete `%APPDATA%\ExamTrainer`.
- **Linux packages:** AppImage and `.deb` include PDFium, SQLite, the PDFium gate and notices.
  They require a normal GTK 3/X11 desktop; the `.deb` declares its system dependencies.
- **macOS:** the DMG is unsigned and not notarized. Apple signing and notarization are still
  required before normal public distribution without Gatekeeper warnings.
- **Android:** the APK is signed with a production key only when the repository's Android signing
  secrets are configured. Otherwise CI signs it with an ephemeral test key. It is not Android
  Debug-signed and not store-ready in that fallback case.
- **iOS:** the attached zip is unsigned and cannot be installed through TestFlight or the App
  Store. Apple certificates, provisioning profiles and App Store Connect upload remain owner
  actions.
- No real UNEC exam PDF is redistributed. Use your own permitted PDFs or the synthetic sample in
  `flutter/test/fixtures/pdf/sample_40.pdf`.

## Platform status

| Platform | Installer/package built | Automated CI checks | Runtime/device verification |
|---|---|---|---|
| Windows x64 | Inno Setup `.exe` | Build, packaging, silent install/update/uninstall and data-preservation smoke | GUI runtime not verified on a real Windows desktop in CI |
| Linux x64 | AppImage and `.deb` | Build, package content/desktop-entry checks, launch smoke under Xvfb | Full manual GUI walkthrough not repeated on every package; see checklist |
| macOS | `.dmg` | Build, DMG mount/content checks, framework and notice checks | Not launched on a real Mac in CI; unsigned and not notarized |
| Android | `.apk` | Build, native library/notice checks, certificate check | Not installed on a physical device |
| iOS | Unsigned `.zip` | Unsigned release build and packaging checks | Not signed, archived for distribution or run on a device |

See [docs/KNOWN_LIMITATIONS.md](docs/KNOWN_LIMITATIONS.md) and
[docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md) for the remaining owner actions and
stable-release criteria.

## Documentation

- [Installation guide](docs/INSTALL.md)
- [Known limitations](docs/KNOWN_LIMITATIONS.md)
- [Release checklist and signing requirements](docs/RELEASE_CHECKLIST.md)
- [Development and build guide](docs/DEVELOPMENT.md)
- [Third-party notices](flutter/THIRD_PARTY_NOTICES.md)
- [Changelog](CHANGELOG.md)
- [License](LICENSE)

## License

The project is MIT licensed. Third-party components and fonts keep their own licenses; see
[flutter/THIRD_PARTY_NOTICES.md](flutter/THIRD_PARTY_NOTICES.md) and the bundled PDFium notices in
`flutter/third_party/pdfium/`.
