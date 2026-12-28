# Release QA Checklist (RC1)

This checklist is written for a tester who has never read the project source code. Run it on a
**disposable copy of test data**. Do not use a real user's only data folder.

## RC1 final verification notes (2026-12-28)

Read `RC1_FINAL_VERIFICATION_REPORT.md` before you start. It has the latest per-blocker evidence,
logs and screenshots.

- **Linux desktop:** a real rendered window was observed under dummy Xorg + software OpenGL +
  Openbox. Verified there: first-run Help, empty and Python-populated Home, History, Results
  review with real PDF content, F11 fullscreen and Escape restore, and real X clipboard copy
  (numbers and summary). The native GTK file picker failed in the stripped test sysroot
  (gdk-pixbuf loader error, an environment limitation); it is **not** verified. No normal GPU,
  Wayland or clean-distro desktop was tested.
- **Android:** use the internal test package
  `RC1_ANDROID_QA/exam-trainer-2.0.0-rc1-test.apk` (SHA-256
  `3be0409594658fc89a35c8440a88793ab34de5386403451fcdf4a8a3f08e0041`, package
  `com.examtrainer.examtrainer`, version 2.0.0 code 1). It is signed with a throwaway test key,
  not Android Debug and not production. Follow `ANDROID_MANUAL_QA.md` as well as this checklist.
  It was **not** installed or run on a device here.
- **Windows/macOS/iOS:** CI configuration exists, but no build has run for these targets here.
  Run the builds first; mark cases Blocked until a real build and machine/device exist.
- A case is Pass only when the tester observed it on the stated platform/device. Do not copy a
  Linux observation or a widget-test result into a different platform row.

## Before you start

### What you need

- A build for the platform under test:
  - **Linux:** the extracted GitHub prerelease Linux asset
    `exam-trainer-linux-x64-2.0.0-rc1.tar.gz` (file `exam_trainer`) or the local folder
    `flutter/build/linux/x64/release/bundle/`.
  - **Android:** download `exam-trainer-android-2.0.0-rc1.apk` and `SHA256SUMS.txt` from the
    GitHub prerelease `v2.0.0-rc1`. Verify the APK hash against `SHA256SUMS.txt`. The APK is
    signed with an ephemeral CI test key, not Android Debug and not production; it cannot be
    published. Install it with `adb install -r exam-trainer-android-2.0.0-rc1.apk` and follow
    `ANDROID_MANUAL_QA.md`.
  - **Windows/macOS/iOS:** build on the matching operating system first; see
    `flutter/README.md`. Use only builds you made from this repository.
- At least two PDF files that contain multiple-choice questions in Exam Trainer format
  (`12. Question text`, options starting with `•` for wrong and `√` for correct). Use synthetic
  fixtures such as `flutter/test/fixtures/pdf/sample_40.pdf` and
  `flutter/test/fixtures/pdf/images_formulas.pdf` for public testing. The real UNEC PDF
  `example/UNEC__1766473181.pdf` is **not redistributed** in the public release branch; use it
  only if you have permission and a local copy.
- Extra test PDFs: a second valid question PDF, a PDF with no questions (or a blank/ordinary
  document), a renamed copy of a valid PDF, and (if available) a password-protected or damaged
  PDF.
- A PDF viewer, a spreadsheet program (for CSV), and a text editor.
- For the migration test: a **copy** of a data folder made by the Python desktop application
  (ask the release owner to provide one, or copy `ExamTrainer` from the Python data location
  listed below).

### Data locations (desktop)

- Windows: `%APPDATA%\ExamTrainer`
- macOS: `~/Library/Application Support/ExamTrainer` (or `~/.local/share/ExamTrainer` if only
  that folder exists)
- Linux: `$XDG_DATA_HOME/ExamTrainer` or `~/.local/share/ExamTrainer`

The data folder contains `exam_trainer.db`, `backups/`, `cache/` and possibly `pdfs/`.

### Keep test data separate (desktop)

Never test on your only real data. Use one of these:

1. **Portable mode:** create an empty file named `portable.flag` next to the app executable
   (`exam_trainer` on Linux, `exam_trainer.exe` on Windows). Data is then stored in a `data`
   folder next to the executable. Remove the flag and the `data` folder after testing.
2. **Environment variable:** start the app with `EXAM_TRAINER_DATA` pointing at a disposable
   folder. Examples:
   - Linux/macOS: `EXAM_TRAINER_DATA=/tmp/exam_trainer_qa ./exam_trainer`
   - Windows (Command Prompt): `set EXAM_TRAINER_DATA=C:\Temp\exam_trainer_qa` then run the
     executable from that window.

### How to record results

For each case record: **Pass / Fail / Blocked**, date, device, OS version, app version
(2.0.0), and evidence (screenshot name, file path, or short note). A case is **Blocked** when
the platform/build needed to run it is missing. Do not mark an untested case as Pass.

Use a fresh test data folder for a full run. Where a case says "note the result", write a short
sentence even when it passes.

---

## A. First launch

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| A1 | Start the app with an empty test data folder. | App opens without a crash. Home shows the first-time/welcome state with no exams yet and an empty library message. Theme defaults to light. | |
| A2 | Wait up to 5 seconds after first launch. If the Help dialog opens automatically, read it and click **Got it** (or close it). Close and reopen the app; wait 3 seconds. | First-run Help opens once. After closing it, the Help dialog does not reopen automatically on the next start. | |
| A3 | Look at the test data folder and the app's data location. | `exam_trainer.db` exists, plus `backups/` and `cache/`. On desktop with a fresh database, a WAL file (`exam_trainer.db-wal`) may exist while the app runs. | |
| A4 | Start the app with `EXAM_TRAINER_DATA` pointing to a folder that cannot be created/written (for example a path inside a read-only location, or a path that is a file, not a folder). | App shows **"The data could not be opened."** with technical details and a note that files were not changed. It does not show an empty library as if data were lost. Close the app; an existing database in a read-only folder must remain unchanged. | |
| A5 | On desktop, open the window at the default size, then try to resize it smaller than about 600x480. Maximize and restore it. | Default window opens centered at about 1180x800 (or fits a smaller display). It cannot be resized below the minimum. Title bar reads **Exam Trainer**. | |
| A6 | On a phone, rotate the device in portrait and landscape on Home. | Layout adjusts without clipped text or controls. Bottom navigation remains usable (phone: bottom bar plus **More**). | |

## B. PDF import

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| B1 | On Home (empty library), click **Add your first PDF** (or go to **New exam -> Browse…**). Choose `flutter/test/fixtures/pdf/sample_40.pdf`, or a permitted local real UNEC PDF if you have one. Wait for reading to finish. | File picker opens. A progress/reading message appears, then the PDF is listed with its question count (700 for the real UNEC PDF). No crash. On mobile, wait for the copy into app storage to finish. | |
| B2 | Import the same PDF a second time via **New exam -> Browse…** or Library -> Add. | App recognises the duplicate and does not create a second library entry for the same content. A duplicate message/toast appears. | |
| B3 | Add a second valid question PDF with a different filename. | Library now has two PDFs. Both show their question counts. | |
| B4 | Add a PDF that has no questions (blank/ordinary document). | A friendly error says the PDF has no questions; it is not added to the library. App remains usable. | |
| B5 | Try to add a non-PDF file renamed with a `.pdf` extension, and a damaged/truncated PDF if available. | Friendly error dialog/toast; the bad file is not added; no crash. | |
| B6 | If available, add a password-protected PDF. | A clear password/encrypted-PDF error; app does not crash or hang. | |
| B7 | (Android/iOS) Import a valid PDF, note its library name, then delete the original picked file using the device file manager (or move it). Open the PDF in the library/start an exam with it. | The imported PDF still works because the app keeps its own copy. The original display name is kept in the library. | |
| B8 | If you have a permitted local copy of a large real PDF (for example the 166-page UNEC file), import it and watch time/memory. Otherwise mark this case Blocked. | Import finishes within a reasonable time without the app closing. Reading progress is visible. Record time and any low-memory warning. | |
| B9 | Rename a library PDF using the rename action; enter only spaces, then a very long name (over 120 characters). | Empty/whitespace name is rejected. Long name is limited or rejected with a clear message; the library stays consistent. | |

## C. Exam setup

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| C1 | Open **New exam**. Select a library PDF (for example `sample_40.pdf`, or a permitted real UNEC copy). Wait for the bank status. | The PDF dropdown shows the library PDF. Status shows the question count and first-last question numbers (for a real UNEC PDF: `✔ 700 questions`). | |
| C2 | Inspect the six mode cards and click each one. | Six modes are available: **Standard, Timed, Practice, Sequential, Endless, Survival**. Each description is readable, the selected card is visibly highlighted, and the configuration panel changes for the selected mode. | |
| C3 | Enter an invalid question range (for example `abc` or `5-2`). Try to start. | A clear validation warning explains the bad range; the exam does not start. | |
| C4 | Enter a valid range such as `1-5` (or `7, 5-10`), then click **All**. | Valid range is accepted with live feedback. **All** resets to the full pool. | |
| C5 | Enter a question count larger than the available pool (for example 9999) and start or preview. | Info/warning explains the count is larger than the pool; the app does not crash. | |
| C6 | Change the question count, shuffle checkbox, and mode-specific fields (timed minutes, survival lives, endless options). Close and reopen New exam. | Settings are remembered as described in the UI/Python defaults; invalid values are rejected or reverted. | |
| C7 | Use **Standard** with 5 questions and click **Start**. | Exam screen opens with the first question, question counter, mode label and five-question pool. | |

## D. All six exam modes

Run each mode with a small count (for example 3-5 questions). Use a test PDF you know, or the
UNEC PDF.

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| D1 Standard | Start Standard with 3 questions. Select answers for all. Click **Finish** (confirm if asked). | No right/wrong feedback is shown before finishing. The result is saved and Results opens. | |
| D2 Timed | Start Timed with 1 minute. Wait for the timer to reach zero without finishing manually. | Timer counts down. At zero, the exam finishes automatically and opens Results (a time-up message may appear first). | |
| D3 Timed manual | Start Timed with 2 minutes, answer and finish manually before zero. | Finish works normally and records elapsed time. | |
| D4 Practice | Start Practice. Select one answer; then try to change it. | The correct/wrong state appears immediately after the first choice. The answer becomes locked and cannot be changed. | |
| D5 Sequential | Start Sequential with 5 questions. Advance through them. | Questions appear in their original PDF order (first N questions), not randomly shuffled. | |
| D6 Endless | Start Endless with the smallest pool available. Answer until the pool is exhausted. | New questions continue one after another without repeats. When no questions remain, the mode finalises/extends as configured without a crash. | |
| D7 Survival | Start Survival with default 1 life and answer one question incorrectly. | Lives/hearts decrease on a wrong answer. At zero lives the game ends and shows a game-over state; correct answers do not remove lives. | |
| D8 Images/formulas | Start an exam containing picture/formula questions (use the UNEC PDF or a test PDF with images). Resize the window and (on phone) rotate. | Images/formulas appear under the stem/options, are not cut off, and match the PDF. Missing pictures show a readable placeholder, not a blank or crash. | |
| D9 Keyboard (desktop) | In an exam, press A-E or 1-5, arrow keys, M, S, X, N, O, and Ctrl/Cmd+Enter. | Letter/number selects or clears an answer; arrows move questions; M marks; S favourites; X marks difficult; N opens the note dialog; O opens the overview; Ctrl/Cmd+Enter follows the finish confirmation. Shortcuts do not fire while typing in a text field. | |
| D10 Overview/notes | Open the overview grid with **O**/the overview button. Jump to a question. Add a note, then delete it. | Overview shows the question grid and current/answered/marked states. Jumping works. Note saves and displays; deleting removes it. | |
| D11 Touch (mobile) | Answer, mark, favourite, difficult, open note, open overview, go next/previous, finish. | Every control is reachable by touch, at least about 48 dp in size, and no control is covered by the system bars or keyboard. | |

## E. Autosave and recovery

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| E1 | Ensure **Autosave sessions** is on (Settings). Start a Standard exam, answer 2 questions, then close/kill the app completely. Reopen it. | Home shows the unfinished-exam banner with **Resume** and **Discard**. Click **Resume**: the same exam and answers are restored. | |
| E2 | In an unfinished exam, press Pause/leave (**Escape** or Back), choose **Pause exam**. Reopen and Resume. | Pausing saves the snapshot; Resume restores the same state. | |
| E3 | Start an exam, answer one question, choose **Pause exam**, return Home, then use **Discard** on the banner (confirm). Reopen the app. | Discard clears the unfinished snapshot; the banner is gone. No completed exam/history entry is created by a discarded exam. | |
| E4 | Turn **Autosave sessions** off in Settings. Start an exam, answer one question, kill the app without Pause/Discard. Reopen. | No unfinished exam from that killed run is offered for Resume. (The old snapshot must not be silently overwritten by mistake.) | |
| E5 | On Android, during an exam press the system **Back** button/gesture. | The leave-exam dialog appears (Pause/Discard/Stay); the app does not silently exit or lose the exam. Choose **Stay** to continue. | |
| E6 | On Android/iOS, start an exam, answer, then send the app to the background and wait 10-30 seconds; reopen. | App returns to the exam with state intact. If Timed, the timer reflects elapsed real time; when time is up, the exam finishes on return. | |
| E7 | If possible, corrupt the saved snapshot (ask the release owner to make a test snapshot invalid) and open the app. | A warning explains the broken snapshot and clears it safely; the app still opens and does not crash. | |

## F. Results and review

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| F1 | Finish an exam with known answers: some correct, some wrong, one unanswered. | Results shows the correct/wrong/unanswered counts and score percentage matching your answers. Time is shown. | |
| F2 | Use the filter chips **All**, **Wrong**, **Unanswered**, **Marked**. | Each filter shows the matching questions only. Counts match the results summary. | |
| F3 | On a marked/favourite/difficult question, use the tool buttons. | Favourite (star), difficult and note states can be toggled; changes are saved. Marked questions remain marked. | |
| F4 | Click **New exam** from Results. | Setup opens for a new exam with the same PDF selected (defaults applied). Results remain in History. | |
| F5 | Click **Retry wrong / unanswered**. | A new exam starts with the wrong/unanswered questions from that attempt. | |
| F6 | Click **Copy numbers** and **Copy summary**, then paste into a text editor (desktop and mobile). | Clipboard contains the question numbers and summary text in the expected human-readable format; paste works on the real platform. | |
| F7 | Open History, select the finished exam, click the **← History** link/back control. | Returns to History without losing the app state. | |
| F8 | Run Results on a phone-sized window and a desktop window with 2x text. | No clipped controls or overflow; buttons remain reachable; long question lists scroll. | |

## G. Library and bookmarks

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| G1 | Open **PDF Library**. Add/rename/categorise a PDF. Create a category, rename it, delete it (confirm). | PDF appears and updates. Category names apply to PDFs. Deleting a category asks for confirmation and does not delete PDFs or question data. | |
| G2 | Change the contents of a test PDF file on disk (keep the same path), then use **Re-read** on that library PDF. | App detects the change, reports updated questions, and keeps notes/bookmarks attached by question fingerprint where the question still exists. Removed questions are kept hidden, not silently destroyed. | |
| G3 | Move a test PDF file to a new path, then use **Locate/Relink** and pick the moved file. | Library points to the new path and questions/data are preserved. Choosing a different/wrong PDF shows a clash/error, not silent data loss. | |
| G4 | Remove a PDF from the library (confirm), then add the same file again. | Removing only hides the library entry and keeps the data. Adding it again restores its questions/notes/history. The source file is untouched on desktop. | |
| G5 | Export bank JSON from the library (desktop and mobile). Open the file in a text editor. | Valid JSON with question text and metadata; the file location is reported by the app. On mobile, confirm the file can be found (Files/USB/file manager). | |
| G6 | Open **Bookmarks**. Add a favourite, a difficult question and a note. Open the note via Bookmarks. | Bookmarks lists each category; opening a question shows its note/options; categories update immediately. | |
| G7 | From Bookmarks, start an exam using the available action. | An exam starts with the selected bookmarked questions and correct mode/config. | |
| G8 | Look at star, flag, check, cross, difficulty and bookmark icons/text. | All symbols render properly (no empty boxes). |

## H. Revision

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| H1 | After an exam with wrong and unanswered questions, open **Revision**. | Active mistake and unanswered counts/lists include the expected questions from that exam. | |
| H2 | Start a revision exam from the mistake list and answer a wrong question correctly. | The question is removed from the active mistake list after the revision exam. `times_wrong`/`times_correct` counters are not reset. | |
| H3 | Clear a single mistake / remove selected from a mistake list (confirm). | Only the selected active mistake entries are cleared; statistics/history remain. | |
| H4 | Revision with multiple PDFs (if two PDFs have data): inspect counts by PDF and start from one PDF. | Counts are shown per PDF; an exam uses one PDF at a time as designed. | |
| H5 | Open Revision when there are no mistakes/unanswered questions. | A clear empty state explains there is nothing to revise; no crash. | |

## I. History

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| I1 | Open **History** after finishing at least two exams. | Exams are listed newest first with date, PDF name, mode and score. Filtering/search controls work if shown. | |
| I2 | Open an exam from History for review. | Review screen shows the stored questions/answers/score/notes for that attempt; unavailable/vanished questions show a warning rather than crashing. | |
| I3 | Export History CSV. Open it in a spreadsheet program. | File opens with correct columns/rows and readable headings (UTF-8; Excel-compatible). | |
| I4 | Check History after renaming/deleting a PDF or changing its questions. | Existing history records remain readable; vanished questions show the documented warning; no history is silently deleted. | |

## J. Statistics

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| J1 | Open **Statistics** with no exams in the test data. | Empty state with an **Start an exam** action; totals are zero; no crash. | |
| J2 | Finish exams on two different days (or use migrated history with dates in 7 and 30-day windows). Open Statistics. | Six summary tiles show totals/accuracy/study time; last-7-day and last-30-day numbers match the known data. Period summary text matches the data. | |
| J3 | Switch the daily-answered chart between **30 days** and **7 days**. | Chart bars/labels change to the selected period; tooltips/labels are readable; the latest-score line chart shows scores 0-100%. | |
| J4 | Inspect the per-PDF table (desktop) and card list (phone). Include a removed PDF if possible. | Rows/cards show each PDF's numbers, including removed PDFs; the layout switches cleanly between table and cards. | |
| J5 | Export statistics CSV and open it. | Valid CSV matching the on-screen period overview/rows, with a Saved message and correct file extension. | |

## K. Settings

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| K1 | Open **Settings**. Switch Light/Dark. Change font size with −/+ and keyboard shortcuts (desktop). | Theme changes immediately and persists after restart. Font size changes and stays within the allowed range (9-20); shortcuts work when not typing in a field. | |
| K2 | Toggle each exam checkbox (fullscreen exams, confirm finish, autosave, etc.), change default mode/count/shuffle. Restart the app. | Each setting persists and affects the relevant behavior (for example default mode appears in New exam; confirm finish controls the finish dialog; fullscreen applies when an exam starts). | |
| K3 | Enter an invalid default count (0, negative, text, huge) and leave the field. | Invalid value is rejected/reverted with feedback; the app does not save a broken value. | |
| K4 | Click **Back up now**. | A backup file is created in `backups/` and the app shows a success/status message. | |
| K5 | Click **Open data folder**. | Desktop: the system file manager opens the data folder (Linux/macOS/Windows). Mobile: a clear message says it is not available and shows the data path. | |
| K6 | Click **Clear exam history…**. First choose No/Cancel; then repeat and choose Yes/Yes (confirm twice). | First attempt cancels and deletes nothing. Second attempt writes a `before-clear-history` backup first, clears history only, and keeps PDFs/settings/notes as designed. | |
| K7 | Check the **Stored in:** path and explanatory text. | Path is readable and points to the test data folder. Long paths are not clipped without a way to read them. | |

## L. Help

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| L1 | Press **F1** (desktop) or choose **How to use**. | Help opens with Getting started / Keyboard & mouse / Tips tabs. Content is readable and scrolls. | |
| L2 | Try to open Help a second time while it is open. | Only one Help dialog/screen exists; the existing one stays focused. | |
| L3 | On a phone, open Help. | Help opens full-screen (or fits the phone) with all tabs scrollable; close/**Got it** is reachable. | |
| L4 | Press **Escape** or close Help. | Help closes and returns to the previous screen without changing exam state. | |

## M. PDF export

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| M1 | Open Results for a finished exam. Click **Export PDF…** (desktop). | A save dialog opens with a suggested name like `exam-results-YYYYMMDD-HHMM.pdf` and `.pdf` extension. Save to a test folder. A Saved/toast confirmation appears. | |
| M2 | Open the exported PDF in a PDF viewer. | File opens. It is A4, has a header/footer, summary/score boxes, questions in exam order, selected/correct answers, notes and marks. Correct/wrong/unanswered counts and percentages match Results. | |
| M3 | Use a results set containing Azerbaijani text, symbols (`✔ ✘ ⚑ ★`), and a question image/formula (or the UNEC PDF). Export and inspect. | Azerbaijani text and images are readable. The exporter now embeds bundled symbol/math/emoji fallback fonts; check unusual glyphs/emoji in notes carefully and record any boxes or missing glyphs. | |
| M4 | Export with the **All**, **Wrong**, **Unanswered** or **Marked** filter (where available). | The exported report includes only the selected filter group, with the filter reflected in the report. | |
| M5 | On a phone, click **Export PDF…**. | If a save dialog appears, choose a location and open the file. If no dialog is available, the app saves to the documented fallback: iOS **Files -> On My iPhone -> Exam Trainer** (Documents); Android app-specific external files folder (check via USB/file manager or a Files app that shows Android/data). Record the exact destination and whether you can open/share the file. | |
| M6 | Export to an unwritable/invalid location (desktop). | A clear write-error dialog appears; the app does not crash and does not show a false success. | |
| M7 | Export a report from History review (if available) and compare with Results export. | Same content/layout rules; filename suggestion and filter behave consistently. | |

## N. Database migration and data preservation

**Never run this on the only copy of real user data.** Use a copy of a populated Python data
folder, and keep the original untouched.

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| N1 | Ask the release owner for a populated Python 2.0 data folder copy containing at least two PDFs, finished exams, notes/favourites/difficult marks, categories, settings, and a saved unfinished snapshot if possible. Record the number of PDFs/exams/notes/settings. | You have a disposable copy and a written list of expected contents. | |
| N2 | Start the Flutter app with `EXAM_TRAINER_DATA` (or portable mode) pointing at the copy. Open Library, History, Bookmarks, Statistics and Settings. | All PDFs, exams/history, notes/bookmarks, categories and settings from the Python data are visible. Counts match the recorded expected list. Nothing is overwritten or deleted. | |
| N3 | Check the `backups/` folder after first launch. | A one-time `before-flutter` backup file exists (when the database had user data), plus any automatic backup expected for the day. | |
| N4 | Close Flutter. Open the same test data folder with the Python application (on a desktop where Python runs), inspect Library/History/Settings/notes and start a read-only check. | Python opens the database/backup and shows the same user data. If you make no changes in Python, it does not corrupt the Flutter data. | |
| N5 | Restore a backup file from `backups/` into a separate test location (copy the backup to a new folder and point `EXAM_TRAINER_DATA` there; rename it to `exam_trainer.db` only in that separate test copy). Start the app. | App opens the restored backup with its PDFs/exams/notes/settings intact; it is not empty or rejected. | |
| N6 | If a database from a newer schema/version is available, open it with the Flutter app. | App refuses it with a clear "newer version" message and does not modify the file. | |
| N7 | With the app closed, copy a populated database and make a deliberate damaged copy (or ask release owner for a corrupt file); point the app at the damaged copy. | Startup failure screen (or safe error) appears with details; the damaged file is not overwritten. Restore from backup works (N5). | |
| N8 | Check User data after removing a PDF from Library/History clearing (on the test copy): confirm source PDF file still exists on desktop and data is recoverable by re-adding. | No source files or hidden data are silently destroyed. | |

## O. App restart and data recovery

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| O1 | After completing several actions (import, note, favourite, exam, settings change), close and reopen the app. | Library, notes/favourites, History, Statistics, theme/font size and unfinished-exam banner (if any) are preserved. | |
| O2 | Kill the app during an active exam (task manager / force stop). Reopen and Resume. | The snapshot restores the exam with answers and marked flags. No completed result was falsely created. | |
| O3 | While the app is closed, rename or move a source PDF (desktop). Reopen and open the PDF in Library/start exam. | The app reports the missing file clearly; it does not crash or silently delete notes/history. Re-link via Library restores access. | |
| O4 | Disconnect/remove the network (if PDFium/native assets are local) and restart the app with existing PDFs. | The app and reading existing PDFs work offline; no first-run download is required at runtime. | |
| O5 | Check the data folder after closing: `exam_trainer.db`, `backups/`, `cache/`; cache files are named by hash/version. Reopen and open the same PDF again. | Second open is fast and reuses the cache. Corrupting a test cache file does not crash; the cache is rebuilt. | |

## P. Platform integration (desktop and mobile)

| ID | Steps | Expected result | Result / evidence |
|---|---|---|---|
| P1 Desktop fullscreen | Press **F11** (or the Fullscreen button) in the app shell; press **Escape** to leave. Start an exam with **fullscreen exams** enabled in Settings and finish it. | Window enters and leaves real fullscreen. Escape leaves fullscreen only when no dialog is open. Exam auto-fullscreen turns on at start and exits when the exam ends. | |
| P2 Desktop theme/help shortcuts | Press **F2**, **F1**, **Ctrl/Cmd + +**, **Ctrl/Cmd + -**. | Theme toggles; Help opens; font size changes. Shortcuts are ignored while editing a text field. | |
| P3 Desktop picker/folder | Use Library Add, Export PDF/CSV/JSON save dialogs, and Settings -> Open data folder on each desktop OS. | Native system dialogs open at a sensible location; files save where chosen; the data folder opens in the system file manager (Finder/Explorer/default Linux file manager). | |
| P4 Mobile system Back | On every screen (Home, Setup, Exam, Results, dialogs, Library, Settings): press Android Back/gesture. | Back follows the expected navigation/dialog close/leave-exam behavior; no screen becomes stuck; data is not lost. | |
| P5 Mobile lifecycle | On Android/iOS, background the app during an exam and during a long statistics/library operation; return after 10-30 seconds. | Active exam state is saved/restored; timed exams account for elapsed time; background task does not crash on return. | |
| P6 Mobile Files/export | Export PDF, CSV and JSON on the device; locate each file with the system Files app / USB; open it in a viewer/spreadsheet. | Files exist, are readable, and are not hidden somewhere unusable. Record exact paths. | |
| P7 Long text/responsive | Set system/app text to a large size (or 2x where available) on phone and desktop. Visit every main screen and open key dialogs (Help, Note, Overview, Confirm, Rename, Category). | No clipped buttons/text, no overflow errors; dialogs scroll; close/confirm controls remain reachable. | |
| P8 Accessibility (basic) | Use keyboard Tab/Enter/Space on desktop; use a screen reader on one platform if available (TalkBack/VoiceOver). | Focus rings are visible; controls are reachable and activate; labels are announced for main buttons and options. Record any gaps. | |

## Final sign-off page

- Tester name: ______________________________
- Date: ______________________________
- Platform / build / commit or artifact hash: ______________________________
- Device model + OS version: ______________________________
- Data set used (fresh / migrated copy / other): ______________________________
- Cases passed: ______ / Failed: ______ / Blocked: ______
- Critical or data-loss failures found (list case IDs and short description):
  ____________________________________________________________
- Evidence location (screenshots, logs, exported files):
  ____________________________________________________________
- Overall recommendation: Release / Do not release (circle one)

Attach all screenshots, exported files and any error text to the audit record. Do not delete
test data until the release owner confirms the audit is closed.
