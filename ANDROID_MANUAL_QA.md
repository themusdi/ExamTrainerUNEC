# Android Manual QA Guide (RC1)

Use this guide to test the RC1 Android build on a physical Android device. Run the test on a
**disposable test data folder**, not on real user data. Do not install or change anything on a
device unless the owner agrees.

No Android device was available during RC1 verification. **Nothing in this guide has been
executed on a device yet.** Record each result as Pass, Fail or Blocked with evidence. Do not
mark an untested case as Pass.

## 1. Test package

| Item | Value |
|---|---|
| APK | GitHub prerelease asset `exam-trainer-android-2.0.0-rc1.apk` from release `v2.0.0-rc1` |
| Size | Shown in the GitHub release asset list |
| SHA-256 | Listed in `SHA256SUMS.txt` attached to the GitHub prerelease and in its release notes |
| Checksum file | GitHub prerelease asset `SHA256SUMS.txt` |
| Package ID | `com.examtrainer.examtrainer` |
| Version | `versionName 2.0.0`, `versionCode 1` |
| Activity | `com.examtrainer.examtrainer.MainActivity` |
| Min / target / compile SDK | 24 / 36 / 36 |
| Native ABIs in APK | `arm64-v8a`, `armeabi-v7a`, `x86_64` |
| Signer DN | Ephemeral `CN=Exam Trainer CI Test Key, O=Exam Trainer` (verify with `apksigner`) |
| Signer certificate SHA-256 | Verify the downloaded release asset with `apksigner`; recorded in the CI log, not fixed in this guide |
| Bundled native libraries | `libpdfium.so`, `libsqlite3.so`, `libpdfrx_pdfium_gate.so` in each ABI |
| Bundled notices | 22 PDFium/licence files in `assets/flutter_assets/assets/licenses/pdfium/` |

### Important signing warning

The CI-built release APK is signed with an **ephemeral CI test key** generated in the GitHub
Actions run. It is **not** signed with the Android Debug certificate and it is **not** signed
with a production key. (An earlier local QA package
`RC1_ANDROID_QA/exam-trainer-2.0.0-rc1-test.apk`, SHA-256
`3be0409594658fc89a35c8440a88793ab34de5386403451fcdf4a8a3f08e0041`, was signed with a local
throwaway key and is not attached to the public release.)

- Use it for manual testing only.
- Do not publish it, upload it to a store, or ship it to users as a production build.
- A future build signed with a different (production) key cannot upgrade this APK in place.
  Uninstall this test APK first when a production-signed test build is available, after exporting
  or backing up any test data you need.
- If the device already has a Play Store or production Exam Trainer installed, uninstall it
  from the test device first or use a separate test device.

## 2. Prerequisites

- An Android device with Android 7.0 or newer (minSdk 24), with at least 1 GB free storage for
  the app, its PDF copy and exports.
- A USB cable with USB debugging enabled, and `adb` installed on the test computer, **or** the
  ability to copy the APK and test PDFs to the phone and install from the device's file manager
  (allow "Install unknown apps" for that file manager).
- Test PDFs:
  - `flutter/test/fixtures/pdf/sample_40.pdf` (synthetic question PDF for quick mode tests).
  - Other synthetic fixtures in `flutter/test/fixtures/pdf/` (for example `two_columns.pdf`,
    `no_questions.pdf`, `images_formulas.pdf`).
  - Optional: a PDF with no questions (or any ordinary non-exam PDF) and a non-PDF file renamed
    with `.pdf`.
  - The real UNEC PDF `example/UNEC__1766473181.pdf` is **not redistributed** in the public
    release branch. Use it only if you have permission and your own copy; do not publish it.
- A PDF viewer, spreadsheet app (for CSV) and text editor on the device.

## 3. Verify the package before install

From the repository root on the computer:

    sha256sum exam-trainer-android-2.0.0-rc1.apk
    cat SHA256SUMS.txt

The printed hash must match the `exam-trainer-android-2.0.0-rc1.apk` line in the release's
`SHA256SUMS.txt` and in the release notes. On Windows PowerShell, use
`Get-FileHash exam-trainer-android-2.0.0-rc1.apk -Algorithm SHA256`.

Optional package check with Android build-tools:

    apksigner verify --print-certs exam-trainer-android-2.0.0-rc1.apk
    aapt2 dump badging exam-trainer-android-2.0.0-rc1.apk

Expected: certificate DN is `CN=Exam Trainer CI Test Key, O=Exam Trainer` (not
`CN=Android Debug`), package `com.examtrainer.examtrainer`, versionCode 1, versionName 2.0.0.

## 4. Install and prepare test data

With USB debugging:

    adb devices
    adb install -r exam-trainer-android-2.0.0-rc1.apk

Connect the test phone by USB, then run on the computer:

    adb shell mkdir -p /sdcard/Download/examtrainer_qa
    adb push flutter/test/fixtures/pdf/sample_40.pdf /sdcard/Download/examtrainer_qa/

If you have a permitted local copy of the real UNEC PDF, you may also copy it to the same
folder. Do not include it in any public upload or issue report.

If you do not use adb, copy the APK and PDF files to the phone's Download folder with a USB
cable or cloud/file manager, then tap the APK and allow installation when prompted.

Record before testing:

- Tester:
- Date:
- Device model:
- Android version / build number:
- ABI (if known; typically `arm64-v8a`):
- APK SHA-256 verified: Yes / No
- Screenshots folder on computer:
- Whether this was a clean install or an upgrade:

## 5. Test cases

Add extra rows or notes as needed. For each case record **Pass / Fail / Blocked**, a short note
and the screenshot or file path. The IDs below map to related cases in `RELEASE_QA_CHECKLIST.md`.

### A. First launch and permissions

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| A-01 | Install the APK and launch Exam Trainer from the app drawer. | App opens without a crash. Home shows an empty library and first-run Help. | |
| A-02 | Read the Help dialog and tap **Got it**. Close the app from Recents and reopen it. | Help closes after **Got it**. On the next launch, first-run Help does not reopen automatically. | |
| A-03 | Rotate the phone to landscape and back on Home, Setup, Exam, Results and Settings. | Layout adjusts without clipped controls; the bottom bar/More menu stays usable. | |
| A-04 | Use the system Back button/gesture on Home, an open dialog, Help, Setup, Exam, Results and Settings. | Each Back action closes the dialog or follows normal navigation. In an exam, the Pause/Discard/Stay dialog appears; the app does not silently lose the exam. | |
| A-05 | Press Home or switch apps during an exam (see E-04). | The app returns to the exam without a crash; state is restored. | |

### B. PDF import (SAF picker and app storage)

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| B-01 | On Home, tap **Add your first PDF** (or New exam -> Browse). Pick `sample_40.pdf` from Download. | The Android system file picker (Storage Access Framework) opens. After selection, a reading/copy progress message appears, then the PDF is listed in the library with its question count. | |
| B-02 | Optional large real PDF: if you have a permitted local copy of `UNEC__1766473181.pdf`, import it and watch progress/time. If not, mark this case Blocked/Not run. | If used: import finishes without a crash or low-memory kill; the library shows 700 questions for the UNEC PDF. Record time and any warning. Do not substitute a synthetic file and call it a real-UNEC pass. | |
| B-03 | Import `sample_40.pdf` a second time under the same or a different name. | The app detects the duplicate content and does not create a duplicate library entry. | |
| B-04 | Install/import the same file again, then delete or move the original picked file in the phone's Files app. Open the library PDF and start an exam. | The library entry still works because the app keeps its own copy in app storage. The original display name is kept. | |
| B-05 | Import a PDF with no questions (ordinary document) and a non-PDF file renamed to `.pdf`. | A friendly error says the PDF has no questions or is invalid; nothing is added; the app stays usable. | |
| B-06 | Rename a library PDF: try only spaces, then a name longer than 120 characters. | Whitespace-only name is rejected; a long name is limited or rejected with a clear message. | |
| B-07 | Try importing a PDF from a cloud provider (Google Drive/OneDrive) through the system picker, if available. | The picker remains usable and the app either imports the selected PDF or shows a clear error if the provider cannot supply it. | |
| B-08 | Close the app after import; reopen it. | The imported PDF remains in the library with its question count. | |

If the system picker crashes or cannot select a file, record the exact step, Android version and
error, and mark the case Blocked/Fail. The Linux test VM had a picker limitation in its stripped
sysroot; Android picker behavior was not observed yet.

### C. Setup and all six exam modes

Use `sample_40.pdf` for quick mode checks. Use a permitted local copy of the real UNEC PDF for the large-pool check if available.

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| C-01 | Open **New exam** and select a library PDF (for example `sample_40.pdf`). | The PDF dropdown lists the library PDF; status shows its question count and first-last numbers (for a real UNEC PDF: `✔ 700 questions`). | |
| C-02 | Look at the mode cards and select each one. | Six modes are present: **Standard, Timed, Practice, Sequential, Endless, Survival**. Each card is selectable and its configuration panel changes. | |
| C-03 | Enter an invalid range (`abc`, `5-2`) and try to start. | A clear validation warning appears; no exam starts. | |
| C-04 | Enter `1-5`, then tap **All**. | The range is accepted with feedback; **All** restores the full pool. | |
| C-05 | Enter a count larger than the pool (for example `9999`). | A warning/info explains that the count exceeds the pool; no crash. | |
| C-06 | Toggle fullscreen exams, confirm-finish, autosave and other setup settings; close and reopen New exam; restart the app. | Settings persist. On a phone, fullscreen toggles are no-ops and do not break the exam. | |
| C-07 | **Standard:** start 3 questions, answer all, tap **Finish** and confirm. | No right/wrong feedback shows during the exam. Finish saves the attempt and opens Results. | |
| C-08 | **Timed:** start with 1 minute; wait for zero. | Timer counts down and finishes automatically at zero; Results opens. | |
| C-09 | **Timed:** start with 2 minutes, answer and finish manually before zero. | Finish works; elapsed time is recorded. | |
| C-10 | **Practice:** select one answer, then try to change it. | Correct/wrong state appears immediately; the answer locks and cannot be changed. | |
| C-11 | **Sequential:** start with 5 questions and advance. | Questions follow the PDF order (first N), not random order. | |
| C-12 | **Endless:** start with the smallest pool and answer to the end. | Questions continue without repeats; the mode finishes/extends as configured without a crash. | |
| C-13 | **Survival:** start with 1 life and answer one question incorrectly. | Lives/hearts decrease on a wrong answer; zero lives ends the game; correct answers do not remove lives. | |
| C-14 | Answer using touch on every control: option, next/previous, mark, favourite, difficult, note, overview, finish. | All controls are reachable, about 48 dp or larger, and not covered by system bars or the keyboard. | |
| C-15 | Open a question with an image/formula from the UNEC PDF; rotate and zoom/resize if controls exist. | The image/formula appears under the stem/option, is not cut off, and matches the PDF. Missing images show a readable placeholder. | |

### D. Notes, overview, bookmarks, results and history

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| D-01 | In an exam, open the overview grid, jump to a question, add a note and delete it. | Overview shows answered/current/marked states; jumping works; note saves and displays; delete removes it. | |
| D-02 | Mark a question (M/star/flag), a favourite and difficult while answering. | States toggle and are visible in the exam and results; they survive finishing the exam and reopening History. | |
| D-03 | Finish an exam with known correct, wrong and one unanswered answer. Open Results. | Correct/wrong/unanswered counts, score percentage and time match your answers. | |
| D-04 | Use the filter chips **All**, **Wrong**, **Unanswered**, **Marked**. | Each filter shows the matching questions only; counts agree with the summary. | |
| D-05 | Tap **Copy numbers** and **Copy summary**, then paste into a note/text app. | Android clipboard contains the question numbers and summary text in the expected format. | |
| D-06 | Tap **Retry wrong / unanswered** and **New exam** from Results. | Retry starts an exam with the wrong/unanswered questions; New exam opens Setup with the same PDF selected. | |
| D-07 | Open **History**; note entries newest first with date, PDF, mode and score. Filter/search if shown. | History shows the finished attempts and their details. | |
| D-08 | Open an attempt from History; tap the back/History control. | Review shows stored questions, answers, score, notes and marks; back returns to History without losing state. | |
| D-09 | Export History CSV if available; open it in a spreadsheet app. | File is valid UTF-8 CSV with readable columns and rows. | |
| D-10 | Open **Bookmarks**. Add a favourite, difficult and note question; open the note from Bookmarks; start an exam from bookmarks if available. | Bookmarks lists each group; opening shows note/options; categories update immediately; exam starts with the selected questions. | |
| D-11 | Open **Revision**. Start a revision exam and answer a wrong question correctly. Clear one mistake with confirmation. | Active mistake/unanswered counts update after a correct revision answer; clearing removes only selected active mistake entries and keeps history/statistics. | |
| D-12 | Open **PDF Library** and **Statistics**; export bank JSON and statistics CSV; open the files. | Library lists PDFs/categories; Statistics shows totals/charts/cards; exported JSON/CSV are valid and readable. | |

### E. Autosave, interruption and recovery

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| E-01 | Ensure **Autosave sessions** is on. Start Standard with 3 questions, answer 2, then remove the app from Recents (or force stop via Settings -> Apps). Reopen. | Home shows the unfinished-exam banner with **Resume** and **Discard**. Resume restores the same exam, answers and marked flags. | |
| E-02 | In an unfinished exam, press system Back, choose **Pause exam**. Reopen and Resume. | The snapshot is saved; Resume restores the same state. | |
| E-03 | Pause an exam, return Home, tap **Discard** on the banner and confirm. Reopen the app. | The unfinished snapshot is gone; no completed exam/history entry was created by the discarded attempt. | |
| E-04 | During an exam, press Home (background the app) for 10-30 seconds, then return. Repeat with the screen locked for 30 seconds. | App returns to the same exam with state intact. A Timed exam accounts for elapsed time and finishes if time expired. | |
| E-05 | Turn **Autosave sessions** off in Settings. Start an exam, answer one question, force stop the app. Reopen. | The killed run is not offered for Resume. | |
| E-06 | While an exam is active, use the system Back gesture and choose **Stay**. | The leave dialog appears; Stay closes it and keeps the exam state. | |
| E-07 | (Optional, destructive test data only) Corrupt the saved snapshot or close the app during a write; reopen. | App opens safely, clears/warns about the broken snapshot, and does not crash. | |

### F. Settings, persistence and data folder

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| F-01 | Open **Settings**; switch Light/Dark; change font size with −/+; restart the app. | Theme and font size change immediately, stay within the allowed range and persist after restart. | |
| F-02 | Toggle each exam checkbox and default mode/count/shuffle; restart. | Each setting persists and affects exam setup/behavior. | |
| F-03 | Enter an invalid default count (0, negative, text, huge) and leave the field. | Invalid value is rejected/reverted with feedback; no broken value is saved. | |
| F-04 | Tap **Back up now**. | A backup file is created in the app's `backups/` folder and the app shows success/status. | |
| F-05 | Tap **Open data folder**. | A clear message says the folder is not available/shared and shows the app data path; no crash. Record the exact path shown. | |
| F-06 | Tap **Clear exam history…**: first cancel; then repeat and confirm. | First cancels without changes. Second writes a `before-clear-history` backup, clears history only, and keeps PDFs/settings/notes. | |
| F-07 | Close and reopen the app after several actions (import, note, favourite, exam, settings). | Library, notes/favourites, History, Statistics, theme/font size and unfinished-exam banner are preserved. | |
| F-08 | Remove a PDF from the library (confirm), then add the same file again. | Removing only hides the library entry and keeps data; re-adding restores questions/notes/history. The source PDF is not deleted. | |

### G. PDF, CSV and JSON export on Android

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| G-01 | Open a finished exam in Results. Tap **Export PDF…** (and CSV/JSON where available). | Either a system save dialog opens, or the app reports the saved fallback path. A success message appears only when the file is written. | |
| G-02 | Find each exported file with the phone's Files app or USB/file manager. Record the exact destination path shown by the app. | Files exist and can be opened. If the Android app-specific external folder is hidden by the file manager, record that and try a USB/MTP or files app that shows `Android/data`. | |
| G-03 | Open the exported PDF in a PDF viewer and the CSV in a spreadsheet app. | PDF opens as A4 with header/footer, summary, questions in order, answers, notes and marks; CSV has correct rows/columns and readable headings. | |
| G-04 | Export a report from a session with Azerbaijani text and a note containing `✔ ✘ ⚑ ★ 😀 ∑ √ ≤` (or use the real UNEC PDF and add such a note). | Azerbaijani glyphs, symbols and emoji render without boxes in the PDF viewer; images/formulas are readable. Record any missing glyphs or layout issues. | |
| G-05 | Export with the **Wrong** or **Unanswered** filter where available. | The PDF includes only that group and states the filter. | |
| G-06 | Export to an unwritable/invalid destination if the picker allows it. | A clear error is shown; the app does not crash or falsely report success. | |
| G-07 | Share/open flow check: try to share or send an exported file from the Files app or viewer. | Record whether the user can find and open/share the file. The app itself has no share sheet; note any friction for RB-11. | |

### H. Optional: Python data folder migration on a device

Only on a disposable test copy. Ask the owner for a populated Python data folder if needed.

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| H-01 | Copy a populated Python data folder into app-accessible test storage, or use the app's documented migration/portable path if available on Android. Open the app. | User PDFs, exams/history, notes/bookmarks, categories and settings are visible; counts match the owner's expected list. | |
| H-02 | Check the `backups/` folder after first launch. | A one-time `before-flutter` backup exists for a populated database, plus any automatic daily backup. | |
| H-03 | Open a backup copy in a separate test location (never overwrite the only original). | Restored database opens with PDFs/exams/notes/settings intact. | |
| H-04 | Open a damaged database copy or a newer-schema database copy (if available). | The app shows a clear startup/error message and does not modify the damaged/newer file. | |

## 6. Known limitations to expect

- **Test signing only:** the APK cannot be published or upgraded in place by a production build.
- **No share sheet:** mobile exports save to a system dialog or app-specific storage; finding
  files may require the Files app, USB/MTP, or an app that can browse `Android/data`.
- **Open data folder:** Android does not open a file manager; Settings shows the path/message.
- **Fullscreen toggles:** on a phone, desktop fullscreen controls are no-ops; the exam still
  works.
- **Native picker:** verify the Android system picker (SAF) carefully; the Linux test VM had a
  sysroot-only picker problem, unrelated to Android.
- **Large real PDF:** the UNEC import copies and parses 166 pages / 700 questions; record time,
  memory pressure and any ANR/close. The parser has real baseline coverage for this one PDF only.

## 7. What to send back

Return this file with results filled in (or a copy with screenshots/exports attached):

- Device model, Android version/build, ABI and free storage.
- Install method and whether it was a clean install.
- Every case marked Pass/Fail/Blocked with short evidence.
- Exact export paths found on the device and whether files opened/shared.
- Any crash, ANR, data loss, missing glyph, picker failure or layout clipping, with steps and a
  screenshot/logcat if possible.
- Whether any test data was migrated from Python and the counts checked.

## 8. Sign-off

- Tester name: ______________________________
- Date: ______________________________
- Device model + Android version + ABI: ______________________________
- APK SHA-256 checked: ______________________________
- Cases passed: ______ / Failed: ______ / Blocked: ______
- Critical or data-loss failures found (list case IDs and short description):
  ____________________________________________________________
- Evidence location (screenshots, exports, logcat):
  ____________________________________________________________
- Recommendation for this build (internal test only): Continue testing / Stop and fix
  ____________________________________________________________
