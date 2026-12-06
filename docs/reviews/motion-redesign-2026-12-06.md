# Native creation and sidebar motion — 2026-12-06

The owner requested different animations for two separate controls and evidence from the running Windows application. A static render or a passing test is not visual acceptance.

## Direction and changes

Planivro is a personal planner. Its motion should feel calm, tactile and responsive, within the existing illustrated/glass themes. The two deliberate moments are the creation control unfolding into its own surface and the navigation panel retreating to give the plan more space. The signature is a connected transformation: the control and the content move together, rather than unrelated items flying over the board.

- Previously the shell conditionally removed the sidebar. Only its icon animated, while the whole 240px navigation disappeared instantly. `SidebarTransition` now keeps the child mounted in a clipped viewport, slides/fades it left while releasing width over 420ms, and reverses from the current state when clicked again. Hidden navigation cannot receive pointer/focus/semantics. The content and header follow the viewport; navigation and task state are preserved.
- The header control has a 44×40 rounded hit area and a native two-stroke menu/panel morph synchronized with the sidebar. It never becomes a back arrow. Hover, focus, tooltip and reduced-motion behavior remain.
- The creation circle now unfolds into one 240×204 frosted surface over 440ms, anchored at the original button. Its shape changes from a circle to a rounded panel; the task/note rows are revealed in sequence inside a matching clip mask. Rows no longer move as separate floating cards. The plus turns into a close glyph, and the surface contracts back to the circle on dismissal. Hover, click, Escape, outside click, keyboard focus and reduced motion remain supported.

## Checks

Eight focused checks passed, covering fast pointer travel into actions, separate action timing, dismissal, actual sidebar intermediate width, rapid reversal, retained input and disabled motion. The initial full suite passed 159 tests. Live Windows review then exposed a real viewport regression: after releasing sidebar width, restoring it left Sunday partly off screen because the horizontal scroll position had been clamped. The board now preserves its right viewport edge across width changes, or stays anchored at Monday when at the start. A regression checks weekend, middle and Monday offsets through the real shell's hide/restore sequence. The final full suite passed 160 tests with three opt-in/render tests skipped, and analysis reported no issues. Source-size (222 files) and formatting checks passed.

The full run also updated three stale expectations: a hidden sidebar is now non-interactive rather than unmounted; the previously shortened font-size control is named “Размер”; enlarged task metadata may require scrolling the existing day list to reach a linked note at 200% text. Assertions for actual note opening, no nested card scroller and sidebar/menu isolation remain.

Windows Release `h-review` was built, opened and inspected through Computer Use. The first live pass recorded both controls and exposed the kanban-position defect described above. After fixing it, the native bundle was rebuilt and the real hide/restore sequence was recorded again: Sunday remained fully visible at the right edge after restoring navigation. The current creation panel was also opened and closed in the final build. No task or note content was edited. One final build is left open.

Evidence is a 30fps window capture, not a test render: `artifacts/motion-redesign-demo.mp4` (12 seconds), with `motion-redesign-plus.gif` and `motion-redesign-sidebar.gif` previews. The demo combines excerpts from two real recording passes, removing idle gaps without changing animation speed. The plus treatment was unchanged between those passes; the sidebar excerpt is from the corrected final bundle. Source recordings are retained locally. The clips and extracted contact sheets were inspected before delivery.

The generated build configuration was restored to `PLANIVRO_LOCAL_REVIEW=false`; the local-review artifact remains separate from ordinary authenticated builds. No ordinary release or Android package was rebuilt. Physical Android, assistive-technology interaction and independent/customer acceptance remain unverified. Logs and video evidence are ignored under `artifacts/motion-redesign-*`.
