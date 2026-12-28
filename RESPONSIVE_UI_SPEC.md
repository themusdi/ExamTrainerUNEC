# ExamTrainerUNEC - Responsive UI Specification (Flutter)

Date: 2026-12-24
Applies to: the Flutter rewrite of every existing screen and dialog. This document defines layout
behaviour only; it does not add features or change workflows. All text, actions, filters, data
fields and messages stay as listed in `FEATURE_INVENTORY.md`.

Design goal: no clipped content, no inaccessible controls, no overlapping widgets and no broken
scrolling on any supported size, orientation or aspect ratio. Where the Tkinter app had a fixed
pixel size or a mouse-only control (audit U-1..U-12, P-1..P-6, A-2..A-7), the Flutter layout below is
the replacement.

---

## 1. Size classes and global rules

### 1.1 Width classes (logical dp)

| Class | Width | Typical devices |
|---|---|---|
| W1 small phone | 320–359 | small Android phones, split-screen |
| W2 large phone | 360–599 | most phones, portrait small tablets |
| W3 tablet / narrow window | 600–839 | 7–8" tablets, half-screen desktop |
| W4 medium | 840–1199 | 10–11" tablets, small desktop windows |
| W5 desktop | 1200–1599 | laptops, 1366x768 and 1440p at 100 % |
| W6 wide | ≥1600 | large monitors, 4K at 150–200 %, ultrawide |

### 1.2 Height classes

| Class | Height | Rule |
|---|---|---|
| H1 short | < 480 | landscape phones, split screens: dialogs full-screen, vertical padding reduced, charts 140–170 dp, bottom bars compact, lists scroll |
| H2 normal | 480–839 | standard portrait phone / tablet |
| H3 tall | ≥ 840 | tablets / desktop; no height-specific stretching |

### 1.3 Orientation and aspect ratio

* Support portrait and landscape everywhere; never lock orientation.
* Landscape phone (e.g. 640x360, 740x360): W3/H1. Two-pane layouts may be used only where stated
  below (exam header/content stays stacked; dialogs open full-screen routes).
* Tablets 4:3 and 16:10: layouts driven by width class only.
* Ultrawide (21:9, 32:9) and maximised 4K: content column has a **maximum width of 1280 dp**,
  centred, with background filling the rest. No full-width text lines longer than 1280 dp.
* Small window on desktop: window minimum 600x480 dp (`window_manager`), initial size 1180x800 dp
  clamped to the screen work area (minus taskbar/menu bar). All layouts must still pass widget
  tests down to 320 dp width because split-screen and enlarged display scaling can go below the
  window minimum.

### 1.4 Spacing

* Page horizontal padding: 16 dp at W1/W2, 24 dp at W3/W4, 32 dp at W5/W6.
* Section gap: 12 dp (W1/W2) to 16 dp (W5+); card inner padding 14–18 dp.
* Grid gaps: 8–12 dp; never less than 8 dp between touch targets.

### 1.5 Scrolling

* Every screen root is scrollable vertically when content exceeds height.
* Lists longer than ~15 items use lazy lists (`ListView.builder`/`SliverList`), not a `Column`.
* Horizontal scrolling is allowed only for wide tables on W3+ and the overview grid; content inside
  a scroll view must not require horizontal scrolling for normal reading.
* Scroll position survives resize/rotation where practical; on filter changes the list resets to top
  (same as Tk); on returning from a dialog the list keeps its position.
* Desktop shows a scrollbar (`Scrollbar`), always visible during scroll; touch uses overscroll glow.

### 1.6 Typography and text scaling

* System text scale 0.8–2.0 is supported (clamp >2.0 to 2.0 to avoid unusable layouts; document).
* No fixed-height containers around text; use `Wrap`, `FittedBox` only for single-line badges with
  a minimum readable size, or flexible rows.
* Single-line values (PDF names, category chips, file paths in one line) truncate with ellipsis plus
  a tooltip/long-press copy; wrapped values (cards, details) use `softWrap` with no maxLines.
* Text inside buttons may wrap to two lines at large scale; buttons grow in height.
* Min body size stays 12 sp at scale 1.0 (existing size offsets: body = base, h2 +2, title +10,
  score +14, small base−3 min 8, key base−1 min 8).

### 1.7 Touch, pointer and keyboard

* Touch target ≥ 48x48 dp on mobile/tablet; desktop clickable controls ≥ 32 dp height.
* Hover states only on desktop/pointer devices (`PointerDeviceKind.mouse`); never required to
  discover an action.
* Visible focus ring: 2–3 dp accent outline, offset 2 dp, contrast ≥ 3:1 against adjacent colours.
  Applies to buttons, cards, mode cards, option rows, list rows, chips, tabs, fields.
* Tab order follows visual reading order. Every action reachable without a mouse/pointer.
* Exam mode cards: focusable, Enter/Space selects, arrow keys move within the group, focus ring
  visible (fixes C-5).
* Desktop shortcuts: same as today (A–H/1–8, arrows/Enter/Home/End, M/S/X/N/O, Ctrl+Enter, F1, F2,
  F11, Ctrl+ +/−, Esc). On macOS accept both Cmd and Ctrl for Ctrl-based shortcuts. Shortcuts are
  disabled while a text field has focus (except Esc where stated), so typing letters in the range
  or note field never answers questions or starts an exam (also fixes U-11 for the range field).
* Mobile: on-screen controls only; no hardware-keyboard dependency. Back button/gesture follows
  route logic and triggers the leave-exam prompt when applicable.

### 1.8 Safe areas and system UI

* Respect `MediaQuery.padding` (notches, status bar, home indicator, rounded corners).
* Bottom navigation and action bars sit above the system gesture area.
* Soft keyboard: `resizeToAvoidBottomInset`; dialogs and scroll views adjust so focused text
  fields stay visible (note editor, range field, search, rename prompts). On open of a text field
  in a scroll view, scroll it into view.

### 1.9 Navigation shell (all screens except full-screen Exam)

The app has 8 destinations: Home, New exam, Revision, PDF Library, Bookmarks, History, Statistics,
Settings. **All 8 are always reachable. Labels are always visible; no icon-only navigation.**

| Width | Navigation chrome |
|---|---|
| W1, W2 (portrait or landscape) | Bottom `NavigationBar` with Home, New exam, Revision, Library, More; **More** opens a bottom sheet listing Bookmarks, History, Statistics, Settings (with labels and icons). Active destination highlighted; if the current screen is one of the More group, More shows the active state and its title is displayed in the app bar. |
| W3 | `NavigationRail` with all 8 destinations (icon + short label below) OR bottom bar + More if height < 480 (landscape phone): choose bottom bar in H1, rail otherwise. |
| W4 | `NavigationRail` extended (icon + label), all 8. |
| W5, W6 | Fixed sidebar 220–240 dp, all 8 icon + label, matching the current Tk sidebar; content takes the remaining width up to the 1280 dp cap. |

Header/top app bar: title of the current screen (and logo "Exam Trainer" on Home/desktop), plus
actions: Help (`?`), Theme toggle, Fullscreen (desktop only). On W1/W2 the three actions collapse
into an overflow menu (`PopupMenuButton`) with the same labels ("How to use F1", "Dark / Light F2",
"Fullscreen F11"); Help remains also reachable as a labelled menu item. Theme toggle was previously
a text chip; keep the chip on W5+, icon button with tooltip on W3/W4, menu item on W1/W2.

Exam screen hides the shell (immersive exam) as in Tkinter; Exit is part of the exam toolbar.
Fullscreen: desktop uses the OS window fullscreen; on mobile an exam already uses the full screen.

---

## 2. Per-screen specifications

Legend for tables: **W1/W2** = phone portrait (stacked); **W3/W4** = tablet/narrow desktop;
**W5/W6** = desktop. "Stack" means single column with vertical scrolling.

### 2.1 Home

| Element | W1/W2 phone | W3/W4 tablet | W5/W6 desktop |
|---|---|---|---|
| Heading | Stack, title wraps | Stack | Stack, max 1280 |
| Unfinished-exam banner | Card: title line, description line; Resume + Discard buttons in a row **below** the text (discard secondary, resume primary); full-width on W1 | Row: text expands, buttons right | Row: text expands, buttons right |
| Empty state | Icon, title, wrapped text, full-width button | centred, max width 480 | centred, max width 480 |
| Stat tiles (4) | 2 columns grid (1 column at W1 with large text scale) | 4 columns or 2x2 depending on 190 dp min tile | 4 columns (FlowGrid min 190) |
| Quick actions | Wrap of buttons, full-width primary on W1 | Row/Wrap | Row |
| Recent PDFs | Each row becomes a small card: name ellipsis + meta line, Start button right; on W1 button moves below | Row: name+meta expand, Start right | Row |
| Last exam | Wrapped text | Wrapped | Wrapped |

No horizontal scrolling. Resume/Discard always visible without horizontal movement.

### 2.2 New exam (Setup)

| Element | W1/W2 phone | W3/W4 tablet | W5/W6 desktop |
|---|---|---|---|
| Empty library state | Icon, text, **Browse for a PDF…** full-width button | centred max 480 | centred max 480 |
| Step 1 PDF | Combobox full-width row 1; **Browse…** button below (W1) or beside (W2+); load status wraps below | Combobox expands + Browse beside | same |
| Step 2 Mode cards | FlowGrid min tile width 230 dp: 1 column at W1 (320–359), 2 columns at W2 where width allows, never clipped; card description wraps; whole card is one focusable/tappable control | 2–3 columns | 3 columns (current Tk 230 min) |
| Step 3 configure | All labels/inputs stack vertically; number + All button in one row; timed/survival fields stack under | Options in one/two columns via Wrap | Options row as today |
| Example range chips | Wrap to multiple lines | Wrap | Wrap |
| Pool feedback | Wraps, never pushes Start off-screen | same | same |
| Start button row | Start button full-width on W1; below it the "or press Enter" hint (desktop only hint on mobile optional; keep text) | left aligned | left aligned |

Validation dialogs are scrollable and keep the Start button available after dismiss.

### 2.3 Exam

Exam uses the full window/screen, with safe-area insets and its own header and action bars.

| Element | W1/W2 phone | W3/W4 tablet | W5/W6 desktop |
|---|---|---|---|
| Header (top) | Two rows: row 1 question counter + mode label + marked chip; row 2 timer chip + answered count; progress bar full width | One or two rows via Wrap; timer/answered right | Single row as today: counter, mode, marked, hearts, answered + timer right; progress bar below |
| Question area | Vertical scroll; card padding 10–12 dp; stem and option rows use wrap = width − horizontal padding − option badge; images scale to available width, never wider than container; long words break (`softWrap`) | width − padding | width capped (content column max 960 dp for readability) |
| Option rows | Full width; letter badge left; text wraps; tap anywhere on row; min height 48 dp; state icon right; selection state = accent border + `sel` bg; locked ok/bad colours | same | same |
| Note line | Wrapped text under stem | same | same |
| Bottom action bar | Fixed bottom bar above safe area: `Previous` (icon+label if space, else icon with tooltip+semantics), `Next`/`Finish` primary, `Overview` icon, `⋮` overflow menu with Mark/Unmark, Favourite, Difficult, Note, Finish exam, Exit (all labels + shortcuts on desktop pointer). Every action reachable with one tap; no action clipped. On H1 (landscape phone) bar stays one row with icons only + tooltips and the overflow menu. | Two-row bar if width < 1024 or text scale > 1.3; otherwise row 1 primary navigation left + primary finish right, row 2 secondary tools (Mark, Fav, Difficult, Note, Exit, Overview); never single clipped row | Original single-row layout when it fits: left Previous/Next/Mark/Fav/Difficult/Note, right Finish exam/Exit/Overview; if measured width is insufficient, automatically wrap to two rows (Wrap/LayoutBuilder), no clipping at 760 px or large fonts |
| Finish exam / Exit | In overflow menu on W1/W2, visible directly on W3+; Finish is always reachable without scrolling | visible | visible |
| Survival hearts | In header; wrap if many lives | same | same |
| Game-over banner | Wraps in content | same | same |

**Overview dialog (`D-04`)**

* W1/W2: full-screen page; sticky header with title, legend (wrapping), Close button; grid scrolls
  vertically (and horizontally only if min button width cannot fit); 5 columns at W1/W2 portrait,
  4–5 at H1 landscape; tile min size 48x48 dp; current question highlighted with accent border and
  bold; marked questions show the flag icon; answered = `ans` colour; tap jumps and closes.
* W3/W4: dialog 90 % width, max 720 dp, scrollable grid 8–10 columns, clamped to height.
* W5/W6: dialog max 900 dp wide, 10 columns as in Tk, scrollable vertically when the bank is large
  (fixes U-5); never extends beyond the screen work area.
* Keyboard: Esc and `O` close; arrow keys move a focus cursor inside the grid, Enter jumps.

**Leave-exam / finish dialogs:** same wording as today with explicit buttons:
"Pause exam" / "Discard exam" / "Stay" (leave) and "Cancel" / "Finish exam" (unanswered questions).
On phones content is scrollable, buttons are stacked vertically when labels do not fit in one row.
Pressing system Back triggers the leave dialog, not an immediate exit.

### 2.4 Results

| Element | W1/W2 phone | W3/W4 tablet | W5/W6 desktop |
|---|---|---|---|
| Score header | Ring (size 110–130, scales with text scale) above or beside the score only when width ≥ 480; title, PDF name, mode, review tag wrap; **stack vertically** on W1/W2 | Ring left, text right, wraps | Ring left, text right |
| Stat tiles | 2x2 grid (1 column at W1 with scale 2.0) | 4 across | 4 across |
| Missing-question warning | Wrapped text | same | same |
| Action bar (History, New exam, Retry, Copy numbers, Copy summary, Export PDF) | Wrap into 2–3 rows; New exam full-width primary at W1; all buttons visible without horizontal scroll; info label below | Wrap | Row as today |
| Filter controls | Segmented control/choice chips for All/Wrong/Unanswered/Marked with counts; wraps 2x2 at W1; min touch 48 dp | single row or wrap | radio row as today |
| Question list | Lazy scroll list (only visible cards built); each card: verdict header, tools (star, hard, note) in a row below the header on W1/W2 or right-aligned on W5+; options reflow; note wraps | header tools right | header tools right |

### 2.5 PDF Library

| Element | W1/W2 phone | W3/W4 tablet | W5/W6 desktop |
|---|---|---|---|
| Top actions | Row 1: **Add PDF(s)…** primary + **Categories…**; Row 2: search field full-width; Row 3 (or combined): category filter full-width | Wrap: actions left, search + filter right | As today: actions left; filter + search right |
| Recently opened | Horizontal wrap of Start buttons, labels ellipsis with tooltip; or 2-column grid on W1 | row | row |
| PDF card | Stack: name (wraps up to 2 lines then ellipsis with tooltip), category chip, status chip on a new line; meta line wraps; path wraps (max 3 lines, copy via long-press or small copy button with semantics); actions wrap: New exam (primary, full width at W1), Rename, Category, Re-read/Locate, Export JSON, Remove (danger) | name + chip first row, status right; meta; path; actions row wrap as needed | as today |
| Empty states | centred, wrap, max 480 | same | same |
| Category filter values | Full-width dropdown; long category names ellipsis | fixed max width | as today |

### 2.6 Revision and Bookmarks (`QuestionList`)

| Element | W1/W2 phone | W3/W4 tablet | W5/W6 desktop |
|---|---|---|---|
| Header + PDF selector | Stack; selector full-width | selector left, rest wraps | selector inline |
| Source checkboxes | Wrap in 2 columns on W1/W2 (labels wrap), 4 across on W5+ | Wrap | single row |
| Most-missed toggle | Own line | own line | own line |
| Count label | Wrapped | same | same |
| Question list | **Card list** on W1/W2/W3 below ~700 dp: each item is a checkable card showing PDF name, #, preview text (wrap 2 lines + tooltip full), flag icons, wrong/right counts, note preview; tap row opens viewer, checkbox selects for multi-select and "Practise selected"; selection bar with count appears when rows selected | DataTable inside horizontal scroll on W4+; row selection via tap/checkbox column | DataTable with horizontal scrollbar (fixes U-4); all columns reachable; column widths auto-size with text scale |
| Bottom actions | Wrap: **Practise these** primary full-width at W1, View/edit, Remove selected/Remove bookmarks | Wrap/row | Row |
| Empty state | Card with emoji replaced by icon + title + description + "Practise these" disabled | same | same |
| No PDF in library | Heading + empty state + button opens Library | same | same |

### 2.7 History

| Element | W1/W2 phone | W3/W4 tablet | W5/W6 desktop |
|---|---|---|---|
| Filter | PDF dropdown full-width | width 300–400 | width 280 |
| Exam list | Card list: date + score badge, PDF name (wrap), mode/kind chip, question counts (correct/wrong/unanswered) in a row, time; tap opens review; long-press or leading checkbox selects for delete? Keep explicit selection: tap selects (highlight) and "Open / review" button opens the selected one; double-tap on desktop equivalent; selection state visible | DataTable with horizontal scrollbar (9 columns) | DataTable with horizontal scrollbar, stretch PDF column (fixes U-4) |
| Actions | Wrap: Open / review (primary, full-width W1), Export history (CSV), Delete selected | Row/wrap | Row |
| Empty state | centred | centred | centred |

### 2.8 Statistics

| Element | W1/W2 phone | W3/W4 tablet | W5/W6 desktop |
|---|---|---|---|
| Stat tiles (6) | 2 columns (min tile 150 dp) | 3 columns | 6 across (min 150) or wrap |
| 7-day / 30-day panels | Stacked vertically | 2 columns if each ≥ 320 dp else stacked | 2 columns |
| Score line chart | Full width, height 170 (W1/W2), 200 (W5+); axis font = body font × 0.75 clamped 10–14 sp; y labels not clipped (left margin scales with widest label); x labels thinned by measured width, min 40 dp apart; summary text below/above for screen readers | same, height 200–220 | height 200, 8 pt bug fixed -> scaled font |
| Daily bar chart | Chart title + 30/7 choice chips wrap; chart as above; on W1 chips below title | title left, chips right | as today |
| Per-PDF table | Card list (PDF name, exams, answered, accuracy, avg, best, time) | DataTable with horizontal scrollbar | table with horizontal scrollbar |
| Export CSV | Full-width button at W1 | left aligned | left aligned |

### 2.9 Settings

| Element | W1/W2 phone | W3/W4 tablet | W5/W6 desktop |
|---|---|---|---|
| Appearance | Theme radio buttons in a row (wrap); font size row with − / value / + and hint below on W1 | row | row |
| Exam checkboxes | Stack, each label wraps, checkbox aligned to top; mode + count stack on W1/W2, inline on W4+ | stack/inline | inline as today |
| Data folder path | Wrap (selectable/copy), explanation wraps to container width (no fixed 760) | same | same |
| Data buttons | Wrap (Back up now, Open data folder, Clear exam history) | row/wrap | row |
| All sections | Root scroll; cards full width | max width 1280 | max width 1280 |

### 2.10 Help dialog

* W1/W2: full-screen route with app bar ("How to use Exam Trainer", Close), tabs scroll horizontally
  if needed; body scrolls vertically; step badges and text wrap; key chips wrap in a row; key column
  auto-sizes to content and wraps (fixes U-7).
* W3/W4: dialog width min(screen − 48, 760), height min(screen − 48, 680), tabs, scrollable.
* W5/W6: 760x680 clamped to work area, resizable; same content.
* Keyboard: Esc closes; focus moves into dialog; close button reachable last.

### 2.11 Question Viewer dialog

* W1/W2: full-screen route; app bar with "Question #n" and Close; content scrolls; bottom action
  bar with favourite/difficult (icon toggle buttons with labels where space allows; state exposed
  to semantics), note, and close; actions wrap to two rows at W1 or large text.
* W3/W4: dialog min(screen − 64, 760) wide, min(screen − 64, 640) tall; resizable; bottom bar
  stays pinned, content scrolls.
* W5/W6: 760x640 clamped to work area and resizable; text wrap computed from current width (no
  fixed 640); option rows and note reflow on resize.

### 2.12 Note editor dialog

* Phone: full-width dialog (`insetPadding 16`), height clamp to 60 % screen or keyboard-adjusted
  available height; text field expands; Save/Cancel in one row, Delete note on the left or second
  row at W1; keyboard insets handled; rotation keeps the draft text.
* Tablet/desktop: max width 520 dp, initial height ~320 dp, resizable, min width 320, min height 220;
  text field scrolls; buttons row: Delete left, Cancel/Save right.
* Esc cancels on desktop; system Back cancels on mobile only when there is no unsaved-change rule
  (current behaviour: cancel loses text after confirm? Tk simply destroys; keep same: Cancel discards,
  no extra prompt).

### 2.13 Category dialog

* Phone: full-screen page or full-width dialog; list scrolls; row = name + PDF count; actions wrap:
  New, Rename, Delete, Close; long names ellipsis with tooltip.
* Tablet/desktop: max 420x380, clamped to work area, resizable with minimum 320x260; list scrolls.

### 2.14 Text prompts (rename PDF, new/rename category) and confirmations

* Material `AlertDialog`: width min(screen − 32, 420 dp); single-line field with label; content
  scrolls; actions stack vertically when two buttons do not fit at large text scale; keyboard opens
  with field focused; Enter submits, Esc cancels; validation errors shown inline or in a follow-up
  warning dialog with the same text.
* Confirmations: width min(screen − 32, 480 dp); scrollable message; explicit action buttons per
  `FEATURE_INVENTORY.md` D-09; destructive action uses `badb` colour; Cancel always available.
* File pickers: OS pickers; no layout responsibility.

---

## 3. Cross-cutting adaptive tests (required for every screen)

For each screen and dialog, widget tests must assert `tester.takeException()` is null (no overflow)
at:
* Sizes (dp): 320x568, 360x640, 390x844, 480x800, 600x960, 720x1280, 800x1280, 1024x768, 1280x720,
  1366x768, 1920x1080, 2560x1600; and landscape phones 568x320, 640x360, 844x390.
* Text scale: 1.0, 1.5, 2.0; themes: light and dark.
* Both orientations where the platform allows rotation.
* Keyboard-only traversal reaches every control in logical order with a visible focus ring.
* Touch targets ≥ 48 dp on mobile widths.
* No action requires horizontal scrolling except inside the wide-table container on W3+ (and the
  action remains reachable on narrower widths through the card layout).

Manual device matrix (to sign off in M10): small Android phone, large Android phone, Android
tablet, iPhone SE-size, large iPhone, iPad, Windows at 100/150/200 %, macOS Retina, Linux at
100/200 %, each in portrait and landscape, light and dark, font scale default and maximum.
