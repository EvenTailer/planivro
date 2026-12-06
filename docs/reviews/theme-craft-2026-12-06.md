# Palette-specific task headers and quieter controls — 2026-12-06

Starting commit: 143edae. The owner rejected the universal green completion treatment, fully recolored task bodies, decorative cover lines, compressed buttons and sidebar toggle. This revision replaces those decisions; earlier review conclusions are not customer acceptance.

## Design and implementation

Planivro remains an illustrated personal planner. The artwork carries the mood; translucent neutral surfaces carry readable content. The signature is an edge-to-edge task status header, with color selected for the individual illustrated world. Existing logo, Manrope type, fourteen appearances, navigation, authentication and task behavior remain.

Completion affects only the task header. Active and completed cards share the same slightly translucent body and readable text. The checked control, explicit status and crossed-out title continue to distinguish completion without depending solely on color. Active headers retain their list tint. Recurring occurrences still use their individual completion state.

| Appearance | Completion header | Cover's companion tone |
| --- | --- | --- |
| Creative Week | Violet ink `#55518B` | Cobalt `#586CB2` |
| Sakura | Tea sage `#526F65` | Plum `#694C67` |
| Cozy cat | Terracotta `#946044` | Olive brown `#686047` |
| Star train | Brass `#82613C` | Midnight `#233F68` |
| Summer coast | Sun-warmed coral `#9C5C51` | Sea teal `#245963` |
| Forest library | Moss `#536D3D` | Forest `#3F5942` |
| Lantern city | Patinated teal `#477775` | Evening ink `#473747` |
| Floating islands | Cloud indigo `#626C9A` | Slate sky `#3A5777` |
| Candy garden | Raspberry `#985879` | Heather `#705376` |
| Winter cabin | Hearth copper `#906448` | Winter slate `#405364` |
| Watercolor mountains | Lichen `#656E50` | Mountain mist `#495E64` |
| Naruto dawn | Burnt amber `#9B592F` | Warm stone `#635047` |
| Anime ocean | Coral `#A15749` | Deep ocean `#305964` |
| Glass depth | Blue slate `#526F8B` | Optical blue `#425B76` |

The former vector cover decoration is removed. Illustrated covers now use a left-hand crop of their own landscape under a tonal gradient. The enlarged crop excludes the anime character on the right. Calendar, week arrows and current-week action share a softly translucent light material and dark readable ink. The board remains the main illustration area.

The header toggle is a conventional three-line menu inside a 40px rounded control with a visible hover/focus target; its existing hide/restore behavior and accessible labels remain. Standard control density replaces compressed desktop density. Secondary filters and day-add actions use outlined controls rather than the same solid fill as primary submission. Week-list day headings are padded, rounded sections with aligned add actions.

The filter dialog has a restrained frosted panel, a proper heading/close action, external field labels, consistently padded fields and a separate action area. Content scrolls within the viewport; actions can wrap on narrow screens. Field semantics, all filter combinations, apply/cancel/reset and date selection are preserved.

## Verification

- All 28 light/dark combinations were rendered in real Flutter as kanban, weekly list and filter dialog: 84 themed captures, plus desktop/tablet/phone, large-text, settings, creation, notes and authentication captures. The list captures include active and completed tasks together. Fourteen contact sheets arrange these actual captures and are indexed in ignored `artifacts/theme-craft-final/index.html`.
- The appearance audit verifies fourteen distinct completion colors, white-on-header contrast at least 4.5:1, equal neutral bodies for both states, different status headers and correct themed artwork. The existing interaction tests continue to verify actual filtering and calendar actions. The calendar add-button finder was updated from FilledButton to OutlinedButton; its click and supported-date assertions remain.
- Focused rendering, filter interaction and cohesion checks passed 6/6. Final rendering and calendar-boundary checks passed 7/7, including the filter dialog at 390px with 130% text and a reachable Apply action.
- Final full suite: **146 passed, 3 opt-in skips**. Analyzer: **no issues**. Formatting: 134 files unchanged. Source size: 210 handwritten files pass, maximum 469 physical lines. Whitespace diff check passes.
- Both Windows Release bundles built successfully: ordinary authenticated release in `app/build/windows/x64/d-prod/runner/Release` and the visibly labelled owner local review in `app/build/windows/x64/d-review/runner/Release`. Generated configuration was restored and decoded to verify `PLANIVRO_LOCAL_REVIEW=false` after review packaging. The compiled bundles were checked for the new task-status keys and filter copy, to distinguish them from earlier builds. Running user instances were left intact; these new native bundles were not launched during this increment.

This is author verification, not independent review or customer approval. No dependencies, migrations, server endpoints, authentication policies or stored user data were changed. Physical Android, screen-reader interaction and device GPU performance remain unverified.
