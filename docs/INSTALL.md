# Installation Guide

This guide is for users installing a published Exam Trainer release. You do not need Flutter,
Dart, Python, pip, PDFium or SQLite installed.

Latest published release: **`v3.0.0-rc1`** (prerelease, not stable). Stable `v3.0.0` is not
published yet. Download all files from the
[GitHub Releases page](https://github.com/themusdi/ExamTrainerUNEC/releases).

Future signed releases use the same package names with their release version (for example
`exam-trainer-3.0.0-windows-x64-setup.exe`). They also include `SHA256SUMS.txt.asc` (GPG
signature), `exam-trainer-release-signing-key.asc`, and build provenance attestations. The
published `v3.0.0-rc1` release is unchanged: its Windows/macOS packages are unsigned and its
Android APK uses an ephemeral test key.

## Verify downloads

Each release includes `SHA256SUMS.txt`. Verify it before installing:

**Linux:**

```sh
sha256sum -c SHA256SUMS.txt
```

**macOS:**

```sh
shasum -a 256 -c SHA256SUMS.txt
```

**Windows (PowerShell):**

```powershell
Get-FileHash .\exam-trainer-3.0.0-rc1-windows-x64-setup.exe -Algorithm SHA256
```

Compare the printed hash with the matching line in `SHA256SUMS.txt`.

When a release includes `SHA256SUMS.txt.asc` and `exam-trainer-release-signing-key.asc`, also
verify the GPG signature and (for public repositories) the build provenance attestation:

```sh
gpg --import exam-trainer-release-signing-key.asc
gpg --verify SHA256SUMS.txt.asc SHA256SUMS.txt
gh attestation verify <release-asset> --repo themusdi/ExamTrainerUNEC
```

## Windows 10/11 (x64)

Package: `exam-trainer-3.0.0-rc1-windows-x64-setup.exe`

1. Run the `.exe` installer. Do not run `.bat` files or use a source folder.
2. The default installation directory is per-user (`%LOCALAPPDATA%\Programs\Exam Trainer` under
   a normal user account); the installer allows choosing another directory.
3. The installer creates a Start Menu entry **Exam Trainer** and an optional Desktop shortcut.
4. Start **Exam Trainer** from the Start Menu. No Flutter, Python, PDFium or SQLite installation
   is required; the installer includes the application, native libraries, fonts and notices.
5. Uninstall from **Settings → Apps → Installed apps → Exam Trainer**. The uninstaller removes
   the application files and shortcuts. **Your data in `%APPDATA%\ExamTrainer` is kept.** To
   delete it, remove that folder yourself after uninstalling.

The testing installer is not Authenticode-signed. Windows SmartScreen may show a warning until
the owner signs installers with a code-signing certificate.

## Linux (x64)

The Linux packages contain the application, PDFium, SQLite, the PDFium gate, fonts and notices.
They need a GTK 3/X11 desktop (a normal desktop environment). The packages do not need Flutter,
Dart, Python or a separate PDFium/SQLite installation.

### AppImage

Package: `exam-trainer-3.0.0-rc1-linux-x86_64.AppImage`

```sh
chmod +x exam-trainer-3.0.0-rc1-linux-x86_64.AppImage
./exam-trainer-3.0.0-rc1-linux-x86_64.AppImage
```

The AppImage needs FUSE on your system. If FUSE is unavailable, run:

```sh
./exam-trainer-3.0.0-rc1-linux-x86_64.AppImage --appimage-extract-and-run
```

To integrate it into your desktop, use your desktop's AppImage integration tool or add a
launcher that points to the AppImage. Deleting the AppImage removes the application; your data
in `~/.local/share/ExamTrainer` (or `$XDG_DATA_HOME/ExamTrainer`) remains.

### Debian / Ubuntu package

Package: `exam-trainer_3.0.0-rc1_amd64.deb`

```sh
sudo apt install ./exam-trainer_3.0.0-rc1_amd64.deb
```

APT installs the declared GTK/X11 runtime dependencies if they are missing. The package
installs:

- `/opt/exam-trainer/` - application, `lib/` native libraries and `data/` assets and notices
- `/usr/bin/exam-trainer` - launcher
- `/usr/share/applications/exam-trainer.desktop` and icon in the application menu

Start **Exam Trainer** from the application menu or run `exam-trainer`. Remove the application
with:

```sh
sudo apt remove exam-trainer
```

Your data in `~/.local/share/ExamTrainer` (or `$XDG_DATA_HOME/ExamTrainer`) is not removed.

## macOS 12 or newer

Package: `exam-trainer-3.0.0-rc1-macos.dmg`

1. Open the DMG.
2. Drag **Exam Trainer** into **Applications**.
3. Open **Exam Trainer** from Applications.

**Signing notice (published RC1):** this testing DMG and app are unsigned and not notarized.
Gatekeeper may block first launch or show a warning. Do not bypass security prompts unless you
trust the source and understand the risk. Future signed releases are Developer ID signed,
notarized and stapled by the release workflow; see [SIGNING.md](SIGNING.md).

To remove the app, drag it to the Trash. Your data in
`~/Library/Application Support/ExamTrainer` (or the legacy `~/.local/share/ExamTrainer`) is kept.

## Android 8.0 or newer

Package: `exam-trainer-3.0.0-rc1-android.apk`

Install the APK on a test device in either way:

```sh
adb install -r exam-trainer-3.0.0-rc1-android.apk
```

Use the actual filename `exam-trainer-3.0.0-rc1-android.apk`, or open the file on the device and
allow installation from that file manager. Minimum Android version: Android 8.0 (API 26).
Architectures included: `arm64-v8a`, `armeabi-v7a`, `x86_64`.

**Signing notice (published RC1):** this APK is signed with an ephemeral CI test key, not a
production key. It is never signed with the Android Debug key, but a test-signed APK is not
store-ready and cannot be upgraded in place by a production-signed APK. Future signed releases
build APK and AAB with the production keystore and check a pinned certificate SHA-256. Check the
release notes and `apksigner verify --print-certs` if in doubt. Uninstalling the app removes
app-private data; export or back up anything you need first.

## iOS

Artifact: `exam-trainer-3.0.0-rc1-ios-unsigned.zip`

This RC1 file is an **unsigned build artifact only**. It is not installed through the App Store
or TestFlight and cannot be installed on a normal device. Future signed releases produce a
signed `.ipa`; the owner must still provide an Apple Developer team, distribution certificate,
provisioning profile, and upload the IPA to App Store Connect. See [SIGNING.md](SIGNING.md).

## First launch

- On desktop, the window opens with the main navigation. Press **F1** for the built-in guide.
- On first launch the app creates its data folder with `exam_trainer.db`, `cache/`, `backups/`
  and `pdfs/` subfolders. A populated database from an older version is opened in place with a
  one-time backup before migration.
- To import a PDF, open **New exam**, choose **Browse…** and select your question-bank PDF, or
  use **PDF Library → Add**. A synthetic sample is available at
  `flutter/test/fixtures/pdf/sample_40.pdf` in the repository for testing.
- If the data folder cannot be opened, the app shows an error instead of starting with an empty
  library.

## Updates

- **Windows:** run a newer installer over the existing installation. The same AppId updates the
  application in place and keeps `%APPDATA%\ExamTrainer`.
- **Linux `.deb`:** install the newer `.deb` with `sudo apt install ./exam-trainer_<new-version>_amd64.deb`;
  user data is kept.
- **Linux AppImage:** replace the old AppImage file; user data is kept.
- **macOS:** replace the app in Applications; user data is kept. Database migrations write a
  backup first.
- **Android:** install a newer APK signed with the same key. Test-signed CI APKs cannot upgrade
  to production-signed APKs; plan a clean install for production builds. Keep the production
  keystore backed up; losing it prevents future updates.

## Troubleshooting

- **Windows SmartScreen warning:** expected for the unsigned testing installer.
- **macOS "cannot be opened" / damaged warning:** expected for the unsigned, not-notarized
  testing build. Use a signed and notarized build for normal distribution.
- **Linux AppImage does not start:** install FUSE or run with `--appimage-extract-and-run`; ensure
  a GTK 3/X11 desktop session is available.
- **Linux `.deb` dependency errors:** use `sudo apt install ./exam-trainer_<version>_amd64.deb`
  rather than `dpkg -i` so APT can install dependencies.
- **Android installation blocked:** allow installation from the file manager used to open the
  APK, or use `adb install`. A test-signed build cannot update a production-signed installation.
