# Planner clarity and working note tools — 2026-12-06

Starting commit: 069c8eb. The owner reported cards touching the day header, unwanted column outlines, the sidebar control looking like a back arrow, unclear schedule/repeat choices, indistinguishable priorities and broken note formatting. Earlier visual reviews are not customer acceptance.

## Implemented

- Day columns have no border in any appearance. The current day is marked only by its header/label. GlassSurface can omit its rim; the board explicitly requests this. Task lists inside columns have 16px top and 10px horizontal padding, retaining scrolling, drag/drop and pinned day headers.
- The sidebar button uses a native vector panel/menu morph with a softly tinted, borderless hit target. There is no back-arrow glyph. Existing hide/restore, motion preferences, focus and tooltip behavior remain.
- Priorities are actual badges in task metadata: red/high, amber/medium and green/low, with different rank glyphs and text. Colors are tuned slightly toward each appearance and independently adapted for dark mode. They no longer inherit the card's common metadata ink.
- Planning choices are “Без срока”, “На дату” and “На неделю”, with checked selection and explanatory copy. Repeat settings are available even before choosing a date; applying a repeat establishes a dated task. Daily, weekly, monthly and yearly repeats are explicit choices. Weekly rules expose all seven days and weekday/weekend shortcuts. End dates are optional, inclusive and pinned with dialog actions so they remain reachable with large text.
- Monthly repeats clamp to the last day of short months while keeping the original day for later months; yearly February 29 repeats use February 28 in non-leap years. Dart expansion, persisted JSON, occurrence completion and PHP validation agree. The JSON record shape is unchanged; no schema migration is required. The API source supports the new enum values; it has not been deployed to hosting.
- The note palette failure was reproduced: Quill's legacy Flutter Material dialog threw `No MaterialLocalizations` inside the application's new Material UI host. The native application now provides both localization boundaries, and Quill popup surfaces receive a matching compatibility theme. The two deprecated-API annotations are narrow compatibility boundaries required by the installed Quill version.
- A palette using application components applies a swatch or validated HEX to the captured text selection, supports cancellation and theme-default reset, and restores editor focus. Existing rich-text persistence and outbox ownership stay in NotesView/workspace repositories. Font size restores focus after selection, rather than prematurely closing an open menu.

## Verification

The palette regression opens the dialog, applies color to the original range, rejects invalid input without closing, preserves color on Cancel and removes explicit color on theme reset. A real application flow uses bold, color, font size, headings, undo/redo, italic, underline, strikethrough, sub/superscript, numbered/bulleted lists, quote and clear-format controls. It checks resulting attributes and saved content after reopening the note. Existing input, keyboard, retry and account-switching tests remain.

Calendar tests cover monthly short-month behavior, leap years, inclusive ends, persistence and independent occurrence completion. The schedule flow applies monthly, weekly weekday and yearly rules through the real dialog. The compact/large-text test verifies the end-date picker stays within the viewport. The all-theme audit verifies distinct priority colors and at least 4.5:1 text contrast in all 28 light/dark combinations. The workspace test asserts no column border and at least 16px clearance beneath the day header.

PHP validator checks passed 3/3, including monthly/yearly dates and existing priority acceptance/rejection; TaskValidator syntax passed. These checks do not use or reset a database. Full server HTTP/database tests and deployment remain outside this local verification.

The full Flutter suite passed 157 tests, with two opt-in live-server tests skipped. After the final small presentation adjustments, four focused suites (rendering, note toolbar, palette and all-theme state audit) passed again. Analysis reported no issues; formatting was unchanged for 142 files; all 219 handwritten source files passed the 500-line limit; `git diff --check` passed.

Real Flutter renders cover 14 appearances in both light and dark modes, including board, list and filters (84 thematic screens). Author inspection used contact sheets for all combinations and full-size glass, task/repeat dialogs, palette, notes and compact/large-text screens. Priority badges differ by semantic color, rank glyph and label; board columns have no outline and cards clear the pinned header. These are rendered widget checks, not an interactive native-device review.

Both Windows Release INSTALL builds completed successfully: `app/build/windows/x64/f-prod/runner/Release` (ordinary authentication gate) and `app/build/windows/x64/f-review/runner/Release` (explicit owner local-review build). Executable, engine, ICU and compiled application files were checked, including the new palette identifiers. Their compiled application hashes differ. The generated build configuration was restored to `PLANIVRO_LOCAL_REVIEW=false` afterward. Existing user application instances were not closed or replaced. SDK config-only commands encounter the previously cached default Visual Studio path; fresh short-path CMake build trees with the installed generator completed successfully.

Screenshots, the review index and logs are ignored under `artifacts/detail-fixes-final` and `artifacts/detail-fixes-*`.

This is author verification, not independent review or customer approval. Physical Android, assistive-technology use and device GPU performance remain unverified.
