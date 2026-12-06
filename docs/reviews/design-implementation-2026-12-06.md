> Historical record of the earlier neutral redesign. The owner rejected that visual direction. Counts, renders and reviewer conclusions below do not verify the later Creative Week implementation. See `creative-week-implementation-2026-12-06.md` for the current increment.

# Planivro redesign: implementation and verification

Date: 6 December 2026. Starting commit: `e1ceff2f6475676272f5fe3c80c02c4d442bf7af`, branch `main`. Changes remain local and uncommitted.

## Research and design

Two designers investigated the current product and relevant public material; an architect implemented the presentation changes; a separate critic, given no authorship role, reviewed the actual renders and requested corrections.

Read the [research and sources](design-research-2026-12-06.md), [independent acceptance](design-critic-2026-12-06.md), and the durable [design system](../../DESIGN.md). The direction is a working weekly spread: existing cobalt identity, clear dates, quiet neutral surfaces and readable personal content.

Implemented desktop header search, stronger planning/date hierarchy, differentiated day columns, neutral task-card borders, consistent metadata, a named primary add action, and full-width mobile agenda by default. Explicit board selection survives section navigation and resizing. Sidebar list titles can occupy two lines. Both themes use coordinated semantic surfaces.

Notes now have a unified document surface and a compact mobile formatting row. When the keyboard opens, the shell passes its visibility explicitly to the editor; filters and padding adapt without recreating the controller or losing selection, drafts, save errors or retry behavior. Mobile task completion and menu targets are 48×48 logical pixels. Business rules, persistence and authorization were not rewritten for this visual change.

## Critic and revisions

The critic rejected the first candidate because a phone keyboard reduced the note editor to 15px; at text scale 1.3 the layout overflowed by 60px. A regression test reproduced both. A first correction exposed a second issue: Scaffold removes viewInsets from its body, making a local inset check ineffective. Passing the keyboard state from the shell fixed this. The final tests enter text, flush it, return to the list and verify the persisted note at scales 1.0 and 1.3, with a 320px keyboard inset.

The critic also requested restoration of two-line sidebar titles, larger mobile task targets and correction of the weekly count wording. These were fixed and visually rechecked. The final candidate was accepted with no open P0/P1 findings in the reviewed change.

## Automated verification

| Check | Result |
| --- | --- |
| Full Flutter suite, including visual renders | **122 passed, 2 skipped** |
| Separate IME/editing/formatting scenarios | **4 passed** |
| `flutter analyze --no-pub` | No issues |
| Dart formatting, all application source and tests | 107 files, no changes required |
| `scripts/check-source-size.ps1` | 182 handwritten files pass; largest 469 lines |
| `git diff --check` | Pass |
| Windows Release CMake build and installation | Pass |

The two skipped tests are opt-in live HTTP account/owner integration tests; this redesign does not change their server implementation. Core text/surface and primary action contrast is asserted at 4.5:1 for both themes. Existing tests continue to cover task creation, recurrence, navigation, draft recovery, SQLite boundaries, account isolation, note formatting and failed writes.

Real Flutter captures are under ignored `artifacts/design-final/`: 1440×900, 900×1100 and 390×844, light/dark board and notes, mobile agenda/board, dialogs, profile/settings and mobile notes with keyboard space reserved, including scale 1.3. These are actual app widgets; the simulated system keyboard itself is not drawn. The sequential phone board image preserves the desktop's selected mode; `planning-list-390.png` shows the agenda and a separate behavior test verifies its fresh-phone default.

Evidence logs: `artifacts/design-tests-final.log`, `design-notes-keyboard-before.log`, `design-notes-keyboard-v2.log`, `design-notes-keyboard-final.log`, `design-cmake-configure.log`, and `design-windows-isolated-build.log`.

## Native Windows verification

The old generated CMake cache referenced the pre-relocation Visual Studio installation. A separate generated `design-review` build directory was configured with the installed Build Tools, using the existing verified ASCII junction to this same checkout. No global runtime, Git ownership policy or Visual Studio setting was changed. An initial concurrent build encountered a native SQLite DLL held by the test run; the build succeeded after tests completed.

Complete Release bundle: `app/build/windows/x64/design-review/runner/Release/`. Keep the executable, DLLs and `data/` together. The application was launched with the separate `artifacts/design-native-review.sqlite` database, its real weekly interface was visually inspected, and its accessibility tree exposed the expected search/navigation/calendar/add controls. Subsequent native input was stopped when the helper reported user input in the foreground; creation/editing behavior is verified by Flutter tests, not claimed as a completed native click-through. The original running application was not replaced.

## Limits

No web target exists for this native Flutter application; browser mockups were not used as app verification. Physical Android hardware, TalkBack, OEM keyboards and device performance remain untested. Client content sync, system reminders, updates and broader owner administration are outside this visual change.

Pinterest remains an incomplete research source. After the user authorized identifying its Chrome window by window titles, the permitted search found no targetable Pinterest window; the dedicated Chrome browser connector also returned `Browser is not available: chrome`. No pin inspection is claimed. The public product research and available image-search material are documented separately. This is an access/tool limitation, not evidence that Pinterest itself is generally unavailable.
