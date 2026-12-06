# Softer emphasis, menu motion and collapsed checklists — 2026-12-06

Starting commit: 4a1d189. The owner asked to reduce the strong colored blocks in every appearance, remove the boxed sidebar toggle, improve its animation and creation-menu motion, and start subtasks collapsed. Prior design reports are not customer acceptance.

## Changes

- Every appearance retains its individual accent and completion palette. Shared theme tokens now mix these colors with the theme surface: the selection/current-day/action surface is 13% accent in light mode and 24% in dark mode, with 86% opacity; the completion header is 18%/30% completion color with 88% opacity. Ink is selected independently for readable text. The task body is unchanged between active and completed states.
- The softer material reaches sidebar navigation, current-day header/frame, primary buttons, the global plus, segmented controls, selected chips and switches. Cover controls use 64% white instead of 86%. Completion still has an explicit label, checked control and crossed-out title; today retains its label and subtle frame.
- The sidebar control is unboxed and closer to the navigation boundary. Its native vector menu/arrow glyph interpolates over 320ms when hiding/restoring the desktop sidebar. Tooltip, keyboard focus and the mobile drawer action remain.
- Creation now opens two individual action surfaces rather than one rectangular panel. They reveal in sequence along short curved paths with opacity and scale, while the plus rotates into a close glyph. Reverse playback dismisses them. The hover corridor is reserved as soon as opening starts, so fast movement to an appearing action cannot accidentally dismiss it. Hover, click, keyboard action, Escape and outside dismissal remain; hidden items cannot receive focus or input. Motion settings and system reduced motion are honored.
- Each newly mounted task checklist starts collapsed, displaying its icon and completion count. A user can open, toggle a step and close it. This is presentation state; saved subtasks and recurrence exceptions are untouched.

## Verification

Focused motion, hover/keyboard creation, checklist, theme and rendering checks passed **16/16**. Animation tests inspect intermediate glyph positions and staggered action translations, then verify settled activation and Escape dismissal; disabled motion is checked separately. Checklist coverage asserts initial collapse, count, expansion, mutation callback and re-collapse.

The appearance audit checks all 28 light/dark variants, translucent selection/completion surfaces, and at least 4.5:1 ink contrast after composition over their task surface. Real Flutter renders include kanban, list and filters for each variant, small-screen/large-text layouts, creation transition frames and both checklist states. Screenshots and the overview index are ignored under `artifacts/soft-motion-final`.

The final full suite, including explicit rendering, passed **151 tests with 2 live-server tests skipped**. Analyzer: no issues. Formatting: 136 files unchanged. Source-size check: 212 handwritten files pass, maximum 469 physical lines. Whitespace diff check passes. The final full suite includes an additional fast-pointer regression that enters the appearing note action during the opening animation and successfully activates it.

Both final Windows Release bundles built successfully after the hover-corridor fix: `app/build/windows/x64/e-review/runner/Release` for labelled owner local review and `app/build/windows/x64/e-prod/runner/Release` for ordinary authenticated use. The generated configuration was restored and decoded to verify `PLANIVRO_LOCAL_REVIEW=false`. Compiled bundles contain the new creation-motion and sidebar controls. Existing running user instances were preserved; the new bundles were not launched during this increment.

This is author verification, not independent review or customer approval. No dependencies, stored data, migrations, authentication or server behavior changed. Physical Android, assistive-technology interaction and device GPU performance remain unverified.
