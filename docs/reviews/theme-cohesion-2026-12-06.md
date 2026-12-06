# Theme cohesion, today and completion — 2026-12-06

Starting commit: e3b91bd. This iteration follows the owner's rejection of the previous weak sidebar styling, subtle completion surfaces, almost invisible current-day styling, active-only default, long settings gallery and flat planning covers. Earlier review conclusions do not constitute customer acceptance of this iteration.

## Implemented

- The sidebar has its own coordinated gradient surface for every appearance, rather than a barely tinted shared neutral. The glass appearance uses the abstract glass wallpaper behind a frosted/translucent sidebar, with readable secondary ink. Character illustrations are not repeated in navigation.
- The upper cover uses coordinated gradients and native vector scenery: mountain contours for mountain/winter/Naruto appearances, small stars for night appearances and flowing contours elsewhere. Glass includes a restrained optical image layer. Copy stays on calm space; controls have their own contrast-preserving surfaces. There are no duplicated anime characters.
- Today has a full primary-colored header, an explicit “Сегодня” label and a two-pixel column frame. The day-add control reverses its colors against that header. Initial current-day positioning is preserved, and a named accessible shortcut returns to today after manual browsing.
- Active tasks explicitly say “В работе”. Completed occurrences use a distinct green surface/ink plus a saturated green status strip with a white checked control and “Выполнено”, in addition to the crossed-out title. This is a semantic completion color across all appearances; it does not rewrite list colors or data. Recurring completion still uses the occurrence state.
- A fresh `TaskQuery` now starts at All, and All counts as zero status filters. Reset restores All. Explicit active/completed selections still work and combine with search, priority and ordering. In-session view state remains deliberate; a user's explicitly selected filter is not reset on every repaint.
- Theme selection is an initially collapsed accordion showing the current appearance. Its expanded gallery has a bounded, independently scrollable height; later account/security controls remain accessible after collapse. Future settings can follow the same section pattern.

## Verification

- Full Flutter suite: **146 passed, 3 opt-in skips**. After final paint/contrast polish, the explicit render and focused cohesion/state audit passed **4/4**.
- A fresh real workspace test shows both active and completed tasks, zero default filters and a solid Today header. Existing filter-composition tests now explicitly request Active where that is the scenario being tested.
- The accordion test verifies the gallery starts unmounted, later account controls are hit-testable, expanded height is bounded and collapse restores the next section.
- All **28** appearance/light-dark combinations were rendered with the themed sidebar, current-day header and paired active/completed tasks. The seven review sheets were visually inspected; full-size glass/Naruto and collapsed settings captures were also inspected. This is author verification, not a new independent critic or customer approval.
- Final analyzer: no issues. Format: 135 files unchanged. Source-size: 211 handwritten files pass, maximum 469 physical lines. Diff whitespace check passes.
- Real Flutter PNGs, seven HTML/PNG sheets and logs are ignored under `artifacts/theme-cohesion-final`. The HTML review index arranges actual app captures; it is not an alternative implementation of the app.

Windows production and local-review Release bundles were built and installed successfully in `app/build/windows/x64/c-prod/runner/Release` and `app/build/windows/x64/c-review/runner/Release`. An initial longer build-directory name hit Windows MAX_PATH in a native plugin; using these shorter build paths resolved it without changing operating-system settings. Generated Flutter configuration was subsequently restored and decoded to verify `PLANIVRO_LOCAL_REVIEW=false`.

The authentication boundary from e3b91bd remains in force: ordinary builds require login, and the owner's visibly labelled local review is a separate explicit build. No server, schema, notification or sync behavior changed. Physical Android, screen-reader use and device GPU performance remain unverified.
