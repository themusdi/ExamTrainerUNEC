# ExamTrainerUNEC - Technical, Functional, Visual and Cross-Platform Audit

Date: 2026-12-23
Scope: current workspace state of the ExamTrainerUNEC project (Python + Tkinter desktop application, files on
branch `freebuff/955d2d74766072b03b64e402`).
Type: audit only. No source file was changed while doing this audit. This report is the only new file.

---

## 0. Audit method, environment and hard limits

### What was actually executed

| Check | Environment | Result |
|---|---|---|
| Read all source, UI, test, build and CI files | Linux VM | Done (all `.py`, `ui/*.py`, `tests/*.py`, `*.bat`, `*.sh`, `README.md`, `.github/workflows/main.yml`) |
| Static syntax check (Python 3.9 grammar via `ast.parse(feature_version=(3,9))`) | Python 3.12 on Linux VM | Passed for all app modules |
| Lint (`pyflakes`) | Linux VM | Only unused imports reported (see A-9, low) |
| Parser comparison, v1 (`git show d542a51^:exam_app.py`) vs v2 (`pdf_parser.py`) | Linux VM | `collect_items`, `is_marker`, `group_questions`, `join_lines`, `parse_ranges` and all constants are byte-identical |
| Swift v1 feature/key comparison (v1 config keys vs v2 legacy import) | Linux VM | All 7 v1 keys (`dark`, `file`, `range`, `count`, `practice`, `shuffle`, `seen_help`) are mapped in `ui/app.py` |
| Contrast calculation of both theme palettes | Linux VM | Done from the hex values in `ui/theme.py` (see section 7) |
| Glyph check for Azerbaijani letters with the only TTF available (`DejaVuSans.ttf`) | Linux VM | `ə ğ ı ö ş ü ç Ə Ğ I İ Ö Ş Ü Ç` all have non-empty glyph masks |
| Automated test suite: `python -m unittest discover -s tests` | Linux VM, Python 3.12, `fake_tk` (no real Tk), no display | **36 tests ran, 36 passed** (about 22 s) |
| YAML parse of `.github/workflows/main.yml` | Linux VM | Valid |
| `bash -n run.sh build.sh`, `python3 -m py_compile ...` | Linux VM | Passed |
| `run.py` with no Tkinter on the host | Linux VM | Exits with the expected Tkinter install hint |

Notes about the test environment: this VM has **no Tkinter package**, **no X display**, **no fonts installed**
(a `DejaVuSans.ttf` had to be copied to `~/.local/share/fonts` from a pip package for the PDF tests), and
`reportlab` had to be installed separately. The GUI tests use `tests/fake_tk.py`, which replaces Tk with a stub.

### What was NOT executed

* No real Tk window was ever opened. No screenshot exists. **No visual or layout claim in this report was
  verified on screen.** Layout findings come from reading the layout code and doing geometry arithmetic; they
  are marked "code-confirmed" (the fixed sizes do not adapt) or "suspected" (the exact visual effect depends on
  font metrics).
* **Windows, macOS, Android and iOS were not run.** The build scripts (`build.bat`, `build.py`) and the
  GitHub Actions workflow were not executed here.
* No physical device, emulator, simulator or high-DPI display was tested.
* No PDF with Azerbaijani question text was exported and inspected by eye (only the font glyph table was
  checked for DejaVu Sans).

### Project shape (current)

* Desktop GUI: Python 3.9+ / Tkinter (`tkinter`, `tkinter.ttk`, `tkinter.font`, `PIL.ImageTk`).
* Core: `pdf_parser.py`, `question_bank.py`, `library.py`, `exam_engine.py`, `exam_stats.py`, `revision.py`,
  `export.py`, `database.py` (SQLite), `config.py`, `tasks.py`, `main.py`.
* UI: `ui/` (11 screen/dialog modules, theme, widgets, charts).
* Launchers: `run.bat` (Windows), `run.sh` (macOS/Linux), `run.py` (all); builds: `build.bat` (Windows,
  calls `build.py`), `build.sh` (macOS/Linux, calls `build.py`), `build.py` (PyInstaller).
* Tests: `tests/test_core.py`, `tests/test_ui_smoke.py` (fake Tk), helpers.
* CI: `.github/workflows/main.yml` (test matrix on Ubuntu/Windows/macOS, Python 3.9 and 3.12; build matrix on
  three desktop systems).
* Dependencies: `pdfplumber>=0.10`, `pypdfium2>=4.0`, `Pillow>=10.1`. Tests also need `reportlab` (not in
  `requirements.txt`).
* **There is no Flutter/Flet code and no Android/iOS target in the repository.** The earlier commits only
  contained a Flet/CI feasibility workflow that referenced missing folders (`poc/`, `ci_feasibility/`); that
  workflow was replaced in the previous step.

---

## 1. Critical bugs

No crash-level defect was reproduced by the automated tests. The items below are the highest-impact issues
found by code inspection. "Critical" here means: blocks the stated cross-platform requirement, loses work, or
makes a core screen unusable under common conditions.

### C-1 - Android and iOS are not supported at all
* Affected: whole application (`main.py`, `ui/*`, `build.py`, `.github/workflows/main.yml`).
* Platform: Android, iOS.
* Condition: any attempt to run the project on a phone or tablet.
* Severity: **Critical** (against the cross-platform requirement).
* Confirmed: Tkinter is a desktop toolkit and is not available on Android/iOS; there is no mobile entry point,
  no mobile build target, no mobile dependency (e.g. Flet/Flutter/Kivy) and no mobile CI job.
* Suggested solution: do the planned Flutter migration for mobile. Until then, state clearly in the README
  that only Windows, macOS and Linux are supported. Do not add Tkinter code for mobile.

### C-2 - Unfinished-exam data can be overwritten by a fresh start without warning
* Affected: `ui/app.py` (`start_exam`), `ui/setup_screen.py`, `ui/dashboard.py`, `database.py` (`session_state`).
* Platform: all desktop.
* Condition: an interrupted exam is saved in `session_state`; the user ignores the Home banner ("You have an
  unfinished exam") and starts a new exam. `ExamScreen.save()` writes the new session snapshot over the old
  one. The old interrupted exam is lost without a second confirmation.
* Severity: **Critical** (data loss of in-progress answers).
* Confirmed in code: `session_state` has exactly one row (`id = 1`); `start_exam` calls `save_state`
  immediately when `autosave_sessions` is on; no check for an existing snapshot.
* Suggested solution: before starting a new exam while a saved snapshot exists, ask to resume/discard/keep;
  or store snapshots per PDF/exam id.

### C-3 - Starting an exam while `autosave_sessions` is off still leaves the old resume banner/snapshot
* Affected: `ui/app.py` (`start_exam`), `ui/exam_screen.py` (`save`), `ui/dashboard.py`.
* Platform: all desktop.
* Condition: user has a paused exam, turns off "Save the running exam automatically", starts another exam and
  finishes it. `finish_exam` clears the snapshot, so the old paused exam is silently removed. If the user
  leaves the paused exam and never finishes the new one, the old snapshot is still offered for resume even
  though it belongs to an older session.
* Severity: **High** (same root cause as C-2).
* Confirmed in code.
* Suggested solution: same as C-2; tie the snapshot to a session id and clear/ask explicitly.

### C-4 - Invisible focus indicator on all ttk controls (keyboard/accessibility blocker)
* Affected: `ui/theme.py` (`apply_style`, `st.configure('.', ..., focuscolor=P['bg'])`).
* Platform: all desktop.
* Condition: user navigates with Tab / Shift+Tab through buttons, entries, combos, radias/check buttons. The
  focus colour is set to the page background colour, so the standard focus outline of the `clam` theme is
  drawn in the background colour and cannot be seen.
* Severity: **Critical for accessibility** (WCAG 2.4.7 Focus Visible fails by design).
* Confirmed in code; visual effect not viewed.
* Suggested solution: use a visible focus colour (e.g. `P['accent']`) and verify on a real screen.

### C-5 - Keyboard-only users cannot change the exam mode
* Affected: `ui/setup_screen.py` (`_mode_card`).
* Platform: all desktop.
* Condition: the six mode cards are `tk.Frame` / `tk.Label` widgets with only `<Button-1>` bindings. They
  cannot receive keyboard focus and cannot be activated with Space/Enter. Tab navigation skips them.
* Severity: **High** (accessibility and keyboard navigation).
* Confirmed in code.
* Suggested solution: make the cards focusable/activatable or mirror them with accessible ttk controls
  (without changing the visual design).

---

## 2. Functional regressions (current implementation vs original v1)

### Comparison summary
The original single-file version (`exam_app.py`, removed in commit `d542a51`) had: PDF choose + parse, range
input, random count, shuffle variants, practice mode, mark-for-review, overview grid, keyboard answers,
elapsed timer, results with filters (all/wrong/unanswered/marked), retry wrong, copy numbers, light/dark
theme, settings in `~/.exam_trainer.json`, help window, resizing/reflow, image rendering.

Checks performed:
* The five parser functions and all parser constants are **byte-identical** to v1 (AST extraction diff).
* All v1 feature areas have an equivalent or a superset in v2 (modes, timed, end-to-end feedback, library,
  history, statistics, exports, notes, revision lists, bookmarks, backups, crash recovery).
* All v1 settings keys are read by `ui/app.py::_import_legacy_settings`.
* The v1 parser cache, fingerprints and question ordering logic are unchanged.

### R-1 - No confirmed functional regression found
* Severity: none / informational.
* Confidence: high for non-GUI logic (36 tests + v1 comparison); **low for real GUI behaviour** because no
  real Tk session was executed on any OS.

### R-2 - First-run flow changed: a PDF must be added to the library before an exam
* Affected: `ui/setup_screen.py`, `ui/library_screen.py` (compared with v1 `show_setup`/`browse`).
* Platform: all desktop.
* Condition: upgrading user from v1 opens v2 and presses "New exam". In v1 there was a "Browse…" button on
  the setup screen. In v2 the setup screen shows "No PDF in the library yet" and points to the library. The
  v1 file is auto-imported after 900 ms only if `~/.exam_trainer.json` had a `file` key and the library is
  opened without errors.
* Severity: **Low** (documented v2 design change, not a defect; listed because the requirement says not to
  silently change behaviour).
* Confirmed in code.
* Suggested solution: keep the v2 behaviour; make sure the README and in-app help say that PDFs live in the
  library.

### R-3 - v1 "Practice mode" checkbox became a mode card; defaults migrate correctly
* Affected: `ui/app.py::_import_legacy_settings`, `ui/setup_screen.py`.
* Platform: all desktop.
* Condition: v1 user had `practice: true`; v2 sets `default_mode = 'practice'` once.
* Severity: none. Confirmed in code and by the v1 key grep. No action required.

### R-4 - v2 added a footer/credit removal (v1 had "© Exam Trainer | Instagram: the.musdi")
* Affected: UI footer (`ui/dashboard.py` / help), historical.
* Severity: **Low** (non-functional branding text).
* Confirmed by diff of v1 source; not a functional regression. No action required unless branding is wanted.

### R-5 - `reconcile_questions` and identical questions (carried over from v1 limitation)
* Affected: `pdf_parser.py::fingerprint`, `database.py::reconcile_questions`.
* Platform: all.
* Condition: two questions with identical text and variants share one fingerprint, so one note/statistic is
  shared and a renumbered file can map both to the same row.
* Severity: **Low**; documented in README. Confirmed by code review, not changed from the old limitation.

---

## 3. UI/UX problems (code inspection; not viewed on screen)

### U-1 - Emoji glyphs used as icons and as the only sidebar label in compact mode
* Affected: `ui/app.py` (`NAV`, `_chip`, header), `ui/widgets.py`, `ui/dashboard.py`, `ui/help_window.py`,
  `ui/setup_screen.py`, `ui/exam_screen.py`, `ui/results_screen.py`, `ui/revision_screen.py`.
* Platform: mainly Linux (minimal installs without `Noto Color Emoji`/`fonts-noto-color-emoji`), possibly
  older Windows/macOS; Android/iOS n/a.
* Condition: below 940 px window width the sidebar collapses to `icon` only (`width=2`), i.e. `🏠 ▶ 🔁 📚 ⭐ 🕘 📊 ⚙`.
  If the emoji font is missing, the user sees empty boxes with no text label at all - navigation becomes
  unreadable. Other icons (`⚑ ★ 🔥 ✔ ✘ ⏳ ⏱ ♾ ❤ ＋`) can render monochrome or as boxes.
* Severity: **High** on affected systems (navigation unreadable), **Medium** generally (cosmetic).
* Confirmed in code; visual result suspected, depends on the host font set.
* Suggested solution: keep a text label/tooltip in compact mode, or use a font-independent icon set.

### U-2 - Fixed-size dialogs and windows on small screens
* Affected:
  * `ui/app.py`: initial `geometry('1180x800')`, `minsize(760, 560)`.
  * `ui/help_window.py`: `geometry('760x680')`, `minsize(520, 420)`.
  * `ui/dialogs.py` (`QuestionViewer`): `geometry('760x640')`, hard-coded `wrap = 640`.
  * `ui/widgets.py` (`NoteDialog`): `geometry('520x320')`.
  * `ui/library_screen.py` (`CategoryDialog`): `geometry('420x380')`.
* Platform: all desktop; worst on 1366x768 at 125-150 % scaling (logical height about 600-728 px), netbooks
  (1024x600) and small virtual machines.
* Condition: none of these calls use `winfo_screenwidth()/winfo_screenheight()` or clamp the window. A
  1180x800 window and a 760x680 dialog can extend below the taskbar or beyond the right edge. `QuestionViewer`
  does not rewarp text when resized; its bottom button bar can be pushed off-screen. `NoteDialog` and
  `CategoryDialog` have no `minsize`, so they can be shrunk until buttons overlap/clip.
* Severity: **High** (content and buttons unreachable; not fixable by the user if the window manager does not
  let them move/resize it).
* Confirmed in code (fixed pixel geometry); exact clipping depends on the screen.
* Suggested solution: clamp initial sizes to the screen and work area, use min sizes, make dialogs resizable
  with scrollable content.

### U-3 - Exam bottom toolbar overflows horizontally
* Affected: `ui/exam_screen.py::render` (bottom bar).
* Platform: all desktop.
* Condition: nine widgets are packed in one row (`← Previous`, `Next/Finish`, `⚑ Mark (M)`,
  `★ Favourite (S)`, `🔥 Difficult (X)`, `📝 Note (N)`, `Finish exam`, `✕ Exit`, `▦ Overview (O)`) on the left
  and right sides. Sum of text + default button padding + margins is about 1000-1100 px at 12 pt. The content
  area at the minimum window width (760 px, compact sidebar) is about 700 px. The right-side buttons (`Finish
  exam`, `Exit`, `Overview`) and/or the last left-side buttons are clipped.
* Severity: **High** (primary actions missing on small windows/large font sizes 9-20 pt).
* Confirmed in code by fixed single-row packing; exact pixel overflow depends on font metrics.
* Suggested solution: wrap the toolbar into two rows or a compact menu when the width is small.

### U-4 - Top rows of History, Revision and Tables clip columns (no horizontal scrollbar)
* Affected: `ui/history_screen.py` (9 columns: widths total 870 px), `ui/revision_screen.py`
  (7 columns: total 1020 px), `ui/widgets.py::make_tree`.
* Platform: all desktop.
* Condition: `make_tree` creates a vertical scrollbar only. The tree is packed into `padx=32` containers.
  At 760-900 px window width the right columns (Score, Time, Note, Right) are cut off and cannot be reached.
* Severity: **High** (data hidden on smaller windows) / **Medium** on 1180 px.
* Confirmed in code plus arithmetic (870 and 1020 px vs about 650-700 px available at minimum width).
* Suggested solution: add a horizontal scrollbar, auto-size/stretch columns, or allow wrapping into cards.

### U-5 - Overview grid grows without limit and has no scrollbar
* Affected: `ui/exam_screen.py::show_overview`.
* Platform: all desktop.
* Condition: 10 buttons per row, one row per 10 questions, no canvas/scrollbar. For 40 questions the grid is
  small; for 200+ questions it exceeds screen height; for the 1 500-question bank used in tests it is about
  150 rows (roughly 5 000+ px) - almost all buttons are off-screen and unreachable.
* Severity: **High** for large banks.
* Confirmed in code.
* Suggested solution: put the grid in the existing scroll helper and/or limit it to a scrollable popup.

### U-6 - Long text and long paths are not wrapped; labels push buttons off-screen
* Affected: `ui/library_screen.py` (PDF name and `p['path']` label without wraplength; "Recently opened" row
  with up to 4 buttons in one row), `ui/dashboard.py` (recent PDF rows), `ui/setup_screen.py`
  (`wraplength=700` constant; combobox text may be wider than the window), `ui/settings_screen.py`
  (`wraplength=760`), `ui/history_screen.py` / `revision_screen.py` (long PDF names in combo/table).
* Platform: all desktop, worse on high DPI where logical width is smaller.
* Condition: a long PDF name or path (common with deep folder trees, non-Latin characters, long Azerbaijani
  file names) widens or clips the card; fixed wraplength values do not follow the actual window width.
  The user's `wrap()` helper exists but is not used in these places.
* Severity: **Medium**.
* Confirmed in code; visual effect suspected.
* Suggested solution: compute wraplength from the current width and truncate with an ellipsis, or make the
  rows wrap.

### U-7 - Help window key column is fixed to 210x30 px
* Affected: `ui/help_window.py` (keyboard tab).
* Platform: all desktop.
* Condition: with font size 14-20 pt (Settings "Font size" or Ctrl +), key chips grow but the frame stays
  210x30 px, so the keys clip or overlap; the right-hand description wraps at 420 px.
* Severity: **Medium**.
* Confirmed in code; visual effect suspected.
* Suggested solution: let the frame size itself (`pack_propagate(True)` without fixed width/height) and wrap
  the rows.

### U-8 - Fixed badge canvas (26 px) and key chips do not scale with font size
* Affected: `ui/widgets.py` (`badge` default `size=26`), `ui/setup_screen.py` (`step` badges).
* Platform: all desktop.
* Condition: at 18-20 pt the single digit in the step badge is larger than the 26 px circle and clips.
* Severity: **Low-Medium**.
* Confirmed in code; visual effect depends on the chosen font.
* Suggested solution: scale the badge size from `FONTS.size` and redraw on theme/font change.

### U-9 - Two dialogs keep stale colours after a theme switch
* Affected: `ui/dialogs.py` (`QuestionViewer`), `ui/library_screen.py` (`CategoryDialog`).
* Platform: all desktop.
* Condition: open the dialog, press F2 (theme toggle). `ui/app.py::apply_theme` rebuilds the screens and the
  help window, but not these Toplevel windows. They keep their old card/background colours and mix them with
  the new palette on their next rebuild (for example the QuestionViewer's button bar after a toggle).
* Severity: **Low**.
* Confirmed in code.
* Suggested solution: track open dialogs in `App` and rebuild/close them on theme change.

### U-10 - Charts always use an 8 pt font, independent of the user's font size
* Affected: `ui/charts.py` (`font=('TkDefaultFont', 8)`).
* Platform: all desktop; worse on high DPI and large displays.
* Condition: the user increases the app font size to 16-20 pt in Settings; chart axis labels stay at 8 pt and
  become hard to read. Long date labels may also overlap at narrow widths.
* Severity: **Medium** (readability).
* Confirmed in code; visual overlap suspected.
* Suggested solution: derive chart fonts from `FONTS` and redraw on font changes.

### U-11 - Setup screen: Enter in the question-range field starts the exam immediately
* Affected: `ui/setup_screen.py::handle_key`.
* Platform: all desktop.
* Condition: the user types `5-61` in the "Which questions?" entry and presses Enter (also Enter on an empty
  or invalid range). The root `<Key>` binding reaches `SetupScreen.handle_key`, which calls `start()` without
  checking focus. A warning appears for an empty pool, but a valid range starts the exam at once.
* Severity: **Low-Medium** (accidental start).
* Confirmed in code.
* Suggested solution: only start on Enter when the focus is not inside a text entry, or bind Enter to the
  Start button explicitly.

### U-12 - Unfinished-exam banner and "Recent PDFs" rows use `side='left'` with a right button
* Affected: `ui/dashboard.py`, `ui/library_screen.py`.
* Platform: all desktop.
* Condition: narrow window with long PDF names; the `Start` / `Resume` / `Discard` buttons can be pushed out
  or overlap the text.
* Severity: **Low-Medium**. Confirmed in code; visual effect suspected.
* Suggested solution: give the text label `fill='x', expand=True` and wrap/ellipsize the name.

---

## 4. Responsive design problems

### P-1 - Window minimum size (760x560) is larger than some supported screens
* Affected: `ui/app.py` (`minsize(760, 560)`, `geometry('1180x800')`).
* Platform: all desktop; critical on 1024x600 netbooks and 1366x768 laptops at 150 % scaling.
* Condition: minimum size cannot shrink, and there is no size adaptation to the display.
* Severity: **High**. Confirmed in code.
* Suggested solution: lower minimums and add responsive breakpoints (like the existing 940 px sidebar
  collapse) for toolbars, tables and stat rows.

### P-2 - No horizontal scrolling anywhere
* Affected: `ui/widgets.py::make_scroll` (vertical only), `make_tree` (vertical only), dialogs, top bars.
* Condition: content wider than the window is clipped, never scrollable.
* Severity: **High**; confirmed in code.
* Suggested solution: add horizontal scrolling where content is fixed-width, or make content reflow.

### P-3 - Fixed pixel paddings and margins everywhere
* Affected: all screens (`padx=32, pady=24`, `padx=24`, `padx=16`, etc.), `FlowFrame` minimum widths (190-380),
  stat card widths, ring size 130.
* Condition: on narrow windows these consume a large share of the width; on large displays the content
  stretches to the full width with very long lines (no max content width).
* Severity: **Medium**.
* Confirmed in code.
* Suggested solution: scale paddings with width and cap the content width on large screens.

### P-4 - Exam screen re-renders the whole screen on every resize step larger than 40 px
* Affected: `ui/exam_screen.py::on_resize`, `ui/results_screen.py::on_resize`, `ui/app.py::_after_resize`.
* Condition: slow drag of the window border re-renders all pictures and labels (results screen: every
  question) multiple times; can look like flicker/freezing with image-heavy PDFs.
* Severity: **Medium** (performance/responsive feel).
* Confirmed in code (logic); actual lag not measured.
* Suggested solution: debounce resize like `_on_configure` does (200 ms), and re-render only the visible
  question.

### P-5 - FlowFrame initial layout uses width 1
* Affected: `ui/widgets.py::FlowFrame`.
* Condition: before the first `<Configure>` event, the grid is laid out in one column; if the Configure event
  does not fire for an unmapped frame, cards stay in one column. In practice Tk fires Configure on map; low
  risk, unverified on real Tk.
* Severity: **Low**. Suspected only.

### P-6 - High-DPI scaling only handled on Windows
* Affected: `main.py`, `ui/theme.py`.
* Platform: Linux (X11/Wayland), macOS.
* Condition: `SetProcessDpiAwareness(1)` is Windows-only. Tk on X11 uses its own scaling based on
  `Xft.dpi`/`tk scaling`; if the desktop does not set it, 4K/200 % laptops show a very small UI. macOS
  Retina scaling depends on the Tk build shipped with Python. On Windows, "system aware" (level 1) can be
  blurry when the window moves to a monitor with a different scale factor.
* Severity: **Medium**; suspected (not tested on any real HiDPI display).
* Suggested solution: verify with real screens; optionally set `tk scaling` from the detected DPI on Linux;
  consider per-monitor v2 awareness on Windows.

---

## 5. Mobile-specific problems

* There is **no mobile version** (see C-1). No screen fits a phone, no touch input exists, no safe-area or
  status-bar handling exists, and the orientation change has no meaning because that code does not exist.
* Therefore the mobile checklist (fits the screen, touch target size, keyboard covering inputs, gestures,
  navigation bar, orientation) cannot be evaluated for the current code. Every item is "not implemented /
  not testable" until the Flutter migration.
* Touch-target guidance that will matter after migration, from the current desktop CSS-like values: ttk
  buttons use padding (14, 7) around 12 pt text (about 28-32 px tall), `Small.TButton` (8, 3) is smaller,
  and sidebar rows use `pady=11` (about 36-40 px tall). All are below the usual 44-48 px touch minimum.
  Confirmed from code dimensions; relevant only to the future mobile UI.

---

## 6. Platform compatibility issues

### PC-1 - macOS `run.sh` cannot reliably be started by double-click
* Affected: `README.md`, `run.sh`.
* Platform: macOS.
* Condition: README says "double-click `run.sh`". Finder does not run `.sh` files by default (they open in
  an editor or Xcode depending on associations); a `.command` file is what runs in Terminal on double-click.
  The first run also needs `chmod +x` (README mentions it).
* Severity: **Medium** (documentation/UX).
* Confirmed by macOS conventions; not tested on a Mac.
* Suggested solution: add a `run.command` wrapper (documentation change only) or state the Terminal command
  only.

### PC-2 - Code signing / notarization is missing for downloaded builds
* Affected: `build.py` (PyInstaller), CI build artifacts.
* Platform: macOS (Gatekeeper blocks unsigned/ad-hoc apps downloaded from the internet), Windows
  (SmartScreen warning for unsigned `.exe`).
* Condition: a user downloads the artifact from CI or a release and runs it.
* Severity: **High** for distribution, **Low** for local use.
* Confirmed by absence of signing steps/options.
* Suggested solution: document the Gatekeeper/SmartScreen bypass for local builds; for distribution, add
  signing and notarization.

### PC-3 - Linux binary portability depends on the build machine's glibc
* Affected: `build.py`, CI `build` job (`ubuntu-latest`).
* Platform: Linux.
* Condition: a PyInstaller one-file binary built on a new Ubuntu may fail on older distributions
  (`GLIBC_2.xx not found`). No .deb/AppImage/flatpak is produced.
* Severity: **Medium** (distribution).
* Confirmed by method (PyInstaller behaviour); not executed here.
* Suggested solution: build on the oldest supported distro or in a container; document the glibc requirement.

### PC-4 - No window icon / application icon
* Affected: `ui/app.py`, `build.py`.
* Platform: Windows and Linux (default Tk feather icon), macOS dock icon (PyInstaller default).
* Severity: **Low** (visual polish/identity).
* Confirmed in code (no `iconphoto`/`iconbitmap`, no `--icon`).
* Suggested solution: add one icon asset and pass it to Tk and PyInstaller.

### PC-5 - Keyboard modifier differences (macOS Command vs Control)
* Affected: `ui/app.py::_key`, `ui/exam_screen.py::handle_key`, `ui/help_window.py`.
* Platform: macOS.
* Condition: shortcuts are documented and coded as `Ctrl + / Ctrl - / Ctrl+Enter` using `e.state & 0x4`. On
  macOS users expect Command; whether the Tk build maps Command to the same mask is not verified. F11 is
  often consumed by Mission Control unless the system setting is changed.
* Severity: **Medium**; suspected.
* Suggested solution: test on a real Mac; accept both Ctrl and Command (state masks) where appropriate.

### PC-6 - File picker return types and defaults
* Affected: `ui/library_screen.py` (`askopenfilenames` returns a tuple on Windows/macOS, may be a tuple on
  X11), `ui/results_screen.py`, `ui/history_screen.py`, `ui/stats_screen.py`.
* Condition: `app.import_pdfs` uses `[p for p in paths if p]`, so both a tuple and a string work. Excel/CSV
  UTF-8 BOM is handled. No issue found. Native dialog appearance differs per OS (expected).
* Severity: none. Confirmed in code.

### PC-7 - Data storage locations
* Affected: `config.py::data_dir`.
* Platform: Windows `%APPDATA%\ExamTrainer`, macOS `~/Library/Application Support/ExamTrainer` (with fallback
  to `~/.local/share/ExamTrainer` if that exists), Linux `$XDG_DATA_HOME` or `~/.local/share/ExamTrainer`,
  portable mode `./data` when `portable.flag` exists, override `EXAM_TRAINER_DATA`.
* Finding: the logic is correct for all three desktops (verified by running it on Linux and by code review
  for the Darwin branch). On macOS the `ROOT` inside the `.app` bundle makes `portable.flag` impractical
  (it would have to be placed inside `Contents/MacOS`) - **Low**; document it or check next to the `.app`.
* Confirmed for Linux; Darwin branch reviewed only (not executed on macOS because the legacy directory existed
  in the test run; the branch is simple).

### PC-8 - SQLite WAL mode on shared/removable drives
* Affected: `database.py` (`PRAGMA journal_mode=WAL`).
* Condition: data folder on a FAT32 USB drive or some network shares - WAL may fail; the code catches
  `sqlite3.DatabaseError` and shows "could not be opened", but there is no fallback to `DELETE` journal mode.
* Severity: **Low-Medium**; suspected.
* Suggested solution: on failure retry without WAL before giving up.

### PC-9 - Platform-specific table of state
| Capability | Windows | macOS | Linux | Android | iOS |
|---|---|---|---|---|---|
| Source runs with Python + Tk | Implemented (not tested here) | Implemented (not tested) | Implemented, tests pass without display | Not supported | Not supported |
| Launcher | `run.bat`, `run.py` | `run.sh`, `run.py` | `run.sh`, `run.py` | none | none |
| Standalone build script | `build.bat` -> `build.py` | `build.sh` -> `build.py` | `build.sh` -> `build.py` | none | none |
| CI job | test + build | test + build | test + build | none | none |
| Data folder | `%APPDATA%` | Application Support | XDG / `~/.local/share` | none | none |
| Open data folder | `os.startfile` | `open` | `xdg-open` | none | none |
| Export fonts | Windows fallback list | macOS fallback list | Linux fallback list + default | n/a | n/a |

---

## 7. Accessibility problems

### A-1 - Focus visibility
See C-4 (`focuscolor=P['bg']`). Confirmed in code.

### A-2 - Clickable labels/frames are not keyboard-operable
* Affected: `ui/app.py` (sidebar navigation items, header chips), `ui/setup_screen.py` (mode cards),
  `ui/widgets.py::option_row`, `ui/widgets.py::chip` (range examples - informational).
* Condition: mouse-only activation; no focus, no key binding, no visible focus ring. Exam answers do have
  keyboard shortcuts (A-E/1-5, arrows), but the sidebar, the theme/help/fullscreen chips and the mode
  selection do not.
* Severity: **High** for keyboard-only users (mode selection is a blocker, see C-5).
* Confirmed in code.
* Suggested solution: use focusable controls or add Tab stops + Space/Enter bindings and focus outlines.

### A-3 - Contrast failures (calculated from `ui/theme.py` hex values)
Measured WCAG 2.1 contrast ratios:

| Colours | Light theme | Dark theme | Use |
|---|---|---|---|
| `warn` on `card` | **2.45** (fail) | 7.61 | "⚠ changed on disk" status, results warning line |
| `okb` on `card` | **4.14** (fail for normal text, OK for large) | 7.00 | "✔ file OK", labels, stats accents, "✔ N questions" |
| `badb` on `bad` | **3.60** (fail) | 4.60 | Game-over banner text is `text on bad` (ok); red text on red background used in option rows? `badb` used for border/icon (`✘`) on `bad` bg |
| `accent` on `sel` | **3.68** (fail) | 3.91 | selected navigation text on selected background |
| `accent` on `bg` | **4.14** (fail) | 5.78 | accent text on page background |
| white on `accent` (Accent buttons) | 4.55 (pass) | **3.16** (fail) | "Start exam", "Resume" etc. in dark theme |
| white on `badb` (Danger button) | 4.71 (pass) | **3.12** (fail) | "Finish exam" in dark theme |
| white on `okb` (where used) | 4.14 (fail) | **2.30** (fail) | used for green labels, not buttons |
| `muted` on `bg`/`card` | 4.52 / 4.97 (pass, barely) | 7.09 / 6.26 (pass) | secondary text |

* Severity: **Medium** (readability; the dark theme buttons and light-theme warning are the worst).
* Confirmed by calculation; not visually judged.
* Suggested solution: darken light `warn`/`okb`, darken dark accent/danger backgrounds or use dark text on
  them, while keeping the visual design.

### A-4 - Text size scaling has an upper limit that breaks fixed-size widgets
* Affected: `ui/app.py::set_font_size` (9-20 pt), `ui/widgets.py::badge`, `ui/help_window.py`, charts.
* Condition: 20 pt causes clipping in 26 px badges, 210x30 key column, 8 pt chart labels stay small.
* Severity: **Medium**. Confirmed in code (see U-7, U-8, U-10).

### A-5 - Long Azerbaijani text and glyph coverage
* Affected: `ui/*` (Tk renders Unicode with the system default font/fallback), `export.py`.
* Condition: the UI font is `TkDefaultFont` with no explicit family. Windows Segoe UI/DejaVu/Liberation
  cover `ə ğ ı ö ş ü ç` in most installations. On stripped Linux systems without fonts, Tk falls back to a
  bitmap font; `export.py` falls back to Pillow's default font if no TTF is found, and Pillow's default
  bitmap font may lack `ə`/`Ə` (boxes in the PDF report only). The DejaVu Sans test on this VM shows all
  Azerbaijani glyphs present in the selected export font; Liberation Sans was not available here to test.
* Severity: **Medium** on minimal Linux; **Low** on standard Windows/macOS.
* Confirmed for DejaVu; suspected for unknown systems.
* Suggested solution: ship a known-good TTF with the app for the PDF report and test export with an
  Azerbaijani sample on each OS.

### A-6 - No accessibility labels/semantics, no localization layer
* Affected: all UI modules.
* Condition: all text is English (hard-coded), there is no translation layer and no screen-reader support
  beyond what Tk exposes. v1 README had an Azerbaijani section; v2 README is English only. Requirement asks
  to note localization consistency - the app has no localization, so QA cannot verify Azerbaijani UI text.
* Severity: **Low-Medium** (depends on product goals; not a defect against v1 functionality which was also
  English-only).
* Confirmed in code.

### A-7 - Touch target sizes
See section 5; relevant after mobile migration. Confirmed from code dimensions.

---

## 8. Performance issues

### PF-1 - Question image cache grows while a bank stays open
* Affected: `question_bank.py` (`_blocks_cache`, `close`, `load`), `library.py::remember` (3-bank cache),
  `ui/results_screen.py::render_list`.
* Condition: `_blocks_cache` stores cropped PIL images for every question viewed. It is cleared only in
  `close()` (when the bank leaves the 3-bank LRU cache) or when its length is checked in `close()`. Viewing
  all questions of a large PDF (the tests use 1 500 questions; pictures are large) keeps every crop in RAM.
  `ResultsScreen.render_list` renders *all* questions of the exam in one pass (`bank.load` for each), so a
  100-question exam with figures loads all crops at once. Each bank also keeps up to 4 full rendered pages at
  2x scale (about 24 MB per bank; up to about 72 MB for three banks).
* Severity: **High** on large illustrated PDFs; **Low** for small text-only PDFs.
* Suspected from code; memory not profiled. The test suite only checks parse time for 1 500 questions.
* Suggested solution: bound the crop cache (LRU) and render results lazily/virtualised.

### PF-2 - Re-render of the whole exam screen on every answer/navigation
* Affected: `ui/exam_screen.py::render`, `option_row`, `add_blocks`.
* Condition: every pick/mark/favourite/note click destroys and rebuilds all widgets of the question. With
  many pictures this means repeated `ImageTk.PhotoImage` creation. Measured response times are not
  available; visual flicker is likely on slow machines.
* Severity: **Medium**. Confirmed in code; not measured.

### PF-3 - No upper bound on dependency versions
* Affected: `requirements.txt`.
* Condition: `pdfplumber>=0.10`, `pypdfium2>=4.0`, `Pillow>=10.1`. A future breaking release would be
  installed automatically. `pdfplumber`'s line/image dictionaries and `pypdfium2`'s render API are used
  directly in the verbatim parser.
* Severity: **Medium** (reproducibility risk); confirmed by file content.
* Suggested solution: pin known-good versions (or ranges with upper bounds) in requirements.

### PF-4 - Unused imports / small technical debt
* Affected: `export.py` (`sys` unused), `library.py` (`CancelledError` unused), `ui/app.py` (`tkfont`,
  `exam_stats`, `revision`, `ExamConfig` unused), `ui/results_screen.py` (`messagebox` unused),
  `ui/revision_screen.py` (`ExamConfig` unused), tests (several unused imports).
* Severity: **Low**; confirmed by `pyflakes`.

### PF-5 - No logging / global exception hook
* Affected: `main.py`, `ui/app.py`, `ui/tasks.py`.
* Condition: an unexpected exception in a Tk callback is printed by Tk to stderr; under `pythonw.exe` on
  Windows stderr is discarded, so the app dies silently or shows a frozen window. Errors inside background
  task callbacks are not logged. There is no crash log file for users to send.
* Severity: **Medium**; confirmed by absence in code.
* Suggested solution: install `sys.excepthook` / `report_callback_exception` writing to a log file in the
  data folder and show a friendly message.

### PF-6 - Synchronous UI work on large operations
* Affected: `ui/results_screen.py::render_list` (loads/renders all questions synchronously with a watch
  cursor), `ui/exam_screen.py::render` (`bank.load` on the Tk thread). PDF parsing and export are safely in
  worker threads (`tasks.py`), which is good.
* Severity: **Medium-Low**; confirmed in code; no timings measured.

---

## 9. Missing automated and manual tests

### Automated (already present)
* 36 tests: parsing, markers, pictures, parse cache, corrupt files, ranges, all modes, scoring, persistence,
  revision rules, library (duplicates, moved/changed/renumbered), statistics, CSV/JSON/PDF export,
  1 500-question parse performance, and fake-Tk GUI smoke tests covering every screen and mode.

### Missing automated checks
1. **Real Tk / headless display tests** (Xvfb on Linux, real Tk on Windows/macOS). Current GUI tests use
   `tests/fake_tk.py`, which ignores geometry, styles, packing and Canvas drawing; layout regressions cannot
   be detected.
2. **Visual regression / screenshots** at multiple window sizes and DPI values (760x560, 1024x768, 1366x768,
   1920x1080, 4K; light and dark; font size 9 and 20).
3. Tests for `run.py`, `run.sh`, `build.py`, `build.bat`, `build.sh` (at least `--help`/syntax and a smoke
   build on CI).
4. Tests for the CI workflow itself (it has never run in this audit; no build smoke-launch step exists).
5. Tests for `config.data_dir()` on all three OS branches (monkeypatch `sys.platform`) and for the macOS
   legacy fallback.
6. Tests for legacy v1 JSON settings import (`_import_legacy_settings`).
7. Tests for **Azerbaijani text**: PDF with `ə ğ ı ö ş ü ç Ə` in questions and variants, exported PDF
   glyph check, JSON/CSV round trip.
8. Tests for database edge cases: corrupt/truncated DB file, backup pruning to 15 files, automatic daily
   backup, migration from `user_version=0` with existing data, `user_version` newer than supported.
9. Tests for the interrupted-exam lifecycle: pause -> start new exam (C-2), resume after PDF edited, resume
   after the question option count changed (partially covered by `from_state`).
10. Tests for `export.get_font()` fallback when no TTF exists (currently only the happy path with DejaVu is
    exercised).
11. Tests for the overview grid with large banks (U-5) and results with 1500 questions (PF-1).
12. Tests for `SettingsScreen.open_folder` on all three platforms (mocked `subprocess`/`os.startfile`).
13. Static analysis (pyflakes/flake8/ruff) and a Python 3.9 matrix run in CI (3.9 is in the matrix, but CI has
    not run yet).
14. Accessibility checks: contrast of palette pairs (can be a unit test), keyboard traversal of the setup
    mode cards and sidebar (C-4, C-5).

### Manual testing still required (cannot be automated in this environment)
* Open the app on real Windows, macOS and Linux screens and check every screen listed in section 3 and 4.
* Resize to minimum, 1366x768, 1920x1080 and 4K with 100/125/150/200 % scaling; portrait-narrow window.
* Test light and dark themes on every screen and open dialog.
* Test font size 9 to 20 on every screen (badges, help keys, charts, toolbars).
* Test a 1 500-question bank: overview grid, exam screen scroll, results rendering, memory use.
* Test a PDF with pictures, formulas and Azerbaijani text.
* Test file dialogs, saving exports into paths with spaces and Azerbaijani characters, read-only folders.
* Test keyboard-only navigation (Tab order, focus rings, Enter/Space, shortcuts).
* Test with system emoji font removed on Linux.
* Test the built executables on clean machines (no Python) for each OS; macOS Gatekeeper prompt; Windows
  SmartScreen prompt.
* Test Android and iOS: not possible now (no app exists).
* Test IME/Azerbaijani keyboard layouts (ə, ğ, ı, ö, ş, ü) in the note editor and range field.

---

## 10. Unverified assumptions

1. **No UI was seen on a real screen.** All visual findings are from code and arithmetic.
2. **Windows and macOS runs were not verified.** `run.bat`, `build.bat`, `run.sh`, `build.py` and the CI
   workflow are untested outside this Linux VM.
3. CI runners: assumed that `actions/setup-python` provides Tkinter on all three OSes (tests do not need
   real Tk, but the build job does); Linux build assumed to bundle Tcl/Tk after `apt install python3-tk
   libtk8.6`. Unverified until the workflow runs.
4. macOS Tk version from python.org and smooth rendering on Retina: assumed, not verified.
5. Liberation Sans/Noto Sans Azerbaijani glyph coverage in `export.py` candidates: assumed; only DejaVu Sans
   was tested here.
6. PyInstaller compatibility with the currently installed `pdfplumber`, `pypdfium2`, `Pillow` and Python 3.12
   (and 3.9 for CI tests): not built here.
7. Emoji rendering on Windows 11/macOS/modern Ubuntu with Noto Color Emoji: assumed mostly fine; not seen.
8. `pdfplumber`/`pypdfium2` behaviour on future versions (unpinned upper bounds): assumed stable.
9. Time-zone behaviour of `finished_at` (local ISO string) and statistics day grouping: assumed consistent
   for single-machine local use; not tested across DST changes or changing the machine time zone.
10. Clipboard on X11 (contents may disappear after the app exits without a clipboard manager): not tested.
11. Real-world PDF structure beyond the reportlab sample (scanned PDFs, encrypted PDFs, rotated pages,
    multi-column layouts) and the verbatim parser's accuracy: parser is unchanged from v1 and tested only
    against the generated sample; no real UNEC PDFs are in the repo.
12. Small file-permission issues (read-only install folder with `portable.flag`, macOS `.app` bundle path)
    were reasoned from code, not exercised.

---

## 11. Recommended fixes in priority order

Ordered for the period **before** starting the Flutter migration. These are recommendations only; nothing was
implemented.

1. **C-2 / C-3 (Critical, data loss):** guard the single session snapshot. Before starting a new exam with an
   existing saved snapshot, ask Resume / Discard / Keep; never overwrite silently.
2. **A-2 / C-5 (High, accessibility):** make mode selection and sidebar/chips keyboard-reachable; fix
   C-4 focus colour (`focuscolor=P['accent']`). Verify Tab order manually on a real screen.
3. **U-2 / P-1 (High, small screens):** clamp `geometry` to screen work area, lower `minsize`, make help
   and question dialogs resizable with scrolling, remove fixed `wrap=640` in `QuestionViewer`.
4. **U-3 / U-4 / U-5 (High, layout):** add a second row/menu for the exam toolbar; add horizontal scrolling or
   reflow for History/Revision tables; make the overview grid scrollable.
5. **U-1 (High on Linux):** keep text labels in the compact sidebar (or tooltips) and test with emoji fonts
   removed.
6. **A-3 (Medium, contrast):** adjust light `warn`/`okb` and dark Accent/Danger button colours to meet
   WCAG AA; add a unit test for palette contrast.
7. **PF-1 (High on big banks):** bound the question crop cache and avoid loading every question in the
   results screen at once.
8. **PF-5 (Medium):** add an exception hook that writes a log file and shows a friendly error.
9. **PC-1 / PC-2 / PC-3 (Medium/High for distribution):** macOS `.command` launcher or README correction;
   document signing/notarization and Linux glibc requirements; add `--icon` and a window icon (PC-4).
10. **PF-3 (Medium):** pin dependency upper bounds and add `reportlab` to a test requirements file.
11. **U-7 / U-8 / U-10 (Medium):** scale badge/help-key sizes and chart fonts with the selected font size.
12. **U-6 / U-11 / U-12 (Medium/Low):** compute wraplength from the live width; do not start an exam on Enter
    inside the range entry; wrap long PDF names and paths.
13. **PC-5 / PC-8 / PC-7 portability notes (Low-Medium):** verify macOS shortcuts and Tk build on a real Mac;
    add a no-WAL fallback; document that `portable.flag` sits inside the `.app` on macOS.
14. **Testing (section 9):** add real-Tk headless GUI tests for Linux CI, a build smoke-launch job on all
    three OSes, Azerbaijani-text export tests, legacy-import and data_dir branch tests, and a documented
    manual checklist for each screen and screen size.
15. **README/docs:** state plainly that Android and iOS are not supported by the current Tkinter app; keep
    the mobile scope in the Flutter migration plan. Also mention the first-run library flow (R-2).

---

## Executive summary

ExamTrainerUNEC (v2.0) is a Tkinter desktop application for Windows, macOS and Linux. Its core logic is in
good shape: the PDF parser is byte-identical to v1, the v1 settings are migrated, all 36 automated tests pass
on Linux (without a display), the database design is careful (backups, migrations, soft deletes, fingerprint
matching), and the data folder logic and build scripts were extended for the three desktop systems.

The honest picture:

* **Mobile (Android, iOS) is not implemented at all.** Tkinter cannot run there. This is the largest gap
  against the stated requirement and the reason for the planned Flutter migration.
* **Nothing was verified on a real screen or on Windows/macOS.** All UI findings come from code and
  arithmetic. The GUI tests use a fake Tk that ignores geometry and drawing.
* **The highest real risks** are: a single crash-recovery snapshot that a new exam silently overwrites
  (data loss); no keyboard access to the mode cards and an invisible focus ring (accessibility); fixed
  window/dialog sizes and single-row toolbars that clip on small screens; PDF tables and the overview grid
  with no horizontal/vertical scrolling; unbounded image crop cache for big illustrated PDFs; missing
  emoji fonts breaking the compact navigation on Linux; contrast failures in the dark theme buttons and
  light-theme warning text; no logging of UI exceptions under `pythonw`.
* **No functional regression from v1 was found** by code comparison and tests. The first-run flow changed
  (PDF must be in the library), which is a v2 design change and should be documented.
* **Technical debt is moderate:** unpinned dependency upper bounds, unused imports, 8 pt hard-coded chart
  fonts, fixed pixel sizes, no signing/icon for builds, and an unexecuted CI workflow.

### Exact next steps

1. Treat this report as the baseline. Do not start the Flutter migration until steps 2-4 are agreed.
2. Fix the data-loss case (C-2/C-3) and the accessibility blockers (C-4/C-5) in the current Tkinter app, even
   if it will later be replaced - they are small and protect existing users.
3. Run the app on real Windows, macOS and Linux machines (checklist in section 9) and record screenshots at
   minimum, 1366x768, 1920x1080 and 4K with 100/150/200 % scaling, light/dark, font size 9 and 20. Confirm
   or dismiss the layout findings in section 3-4 before designing the Flutter screens.
4. Fix the highest-value layout and performance items (U-2 to U-5, PF-1, U-1, A-3) or record them as
   explicit parity requirements for the Flutter UI.
5. Push this branch and let `.github/workflows/main.yml` run once on GitHub to verify the Windows/macOS/Linux
   tests and builds; add a launch smoke step to the build job.
6. Use the confirmed problem list (sections 1-8) as the acceptance checklist for the Flutter migration, and
   add the missing tests from section 9, starting with real-Tk GUI tests and Azerbaijani text export tests.
