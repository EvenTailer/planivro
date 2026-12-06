# Priority readability — 2026-12-06

The owner found the previous 12px priority badges too small and visually weak in the glass appearance. This increment changes the shared priority presentation used by kanban, agenda and list cards, as well as the task priority picker. Task data and persistence do not change.

- Full labels identify high, medium and low priority. Text is 14px semibold, rank icons 20px, and the badge is at least 36px high, with 10px horizontal/6px vertical padding.
- High is red, medium amber, low blue. Low no longer overlaps the green completion convention. Each has a different rank icon, so the distinction does not depend solely on color. The same icons appear in the editor menu.
- Semantic ink has separate light/dark values, gently adjusted toward each appearance. Badge fills are opaque blends with the appearance's task surface; glass artwork cannot alter their local contrast. Other controls and surfaces retain the existing translucent styling.
- Labels wrap in narrow cards with enlarged text instead of being clipped or reduced.

## Checks

The existing 28-mode theme audit and two compact/large-text form tests passed (3 tests). A new narrow-card check passed for all 28 modes at 200% text. The actual application render suite passed and generated updated board/list/filter screens for all appearances, plus compact layouts. All 28 board states were inspected using crops showing the three priorities together. Analysis reported no issues, formatting passed, and the source-size check passed for 220 files. No full-suite or server rerun was needed for this presentation-only change.

Windows Release `g-review` completed successfully. The new executable was launched and its real window inspected through Computer Use: the owner's existing medium/low/high tasks showed the larger full labels in list and kanban views, and light/dark switching preserved the distinction. The live saved appearance was Floating Islands; the other appearances, including Glass Tide, were inspected in the real Flutter render suite. An extra instance opened during window-discovery recovery was closed gracefully; one current `g-review` window remains open, restored to the original light mode and kanban. Task records were not edited.

The generated build configuration was restored to `PLANIVRO_LOCAL_REVIEW=false`; the separate local-review bundle does not alter ordinary authentication policy. No ordinary release or Android package was rebuilt. Physical Android and independent/customer acceptance remain unverified. Render evidence and logs are ignored under `artifacts/priority-readability-*`.
