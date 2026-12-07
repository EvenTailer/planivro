# Planivro — creative week

## Startup and quiet status, 2026-12-07

The welcome screen keeps the existing Manrope, vector mark and palette, following
Unslop polish guidance (Damir Sokolovsky, attribution below). The startup mark
fades and rises by 12px during one 850ms entrance, then reveals the actual screen;
disabled motion skips the entrance. Initialization stays mounted underneath it.
Signed-out users see a responsive sign-in/registration panel, with a quiet weekly
motif on spacious screens. The same form state survives keyboard and layout
changes. Saved authenticated sessions continue to their workspace.

Background synchronization uses a stable cloud action: green after a successful
exchange, red for errors or conflicts, and neutral before the first check. Neither
automatic nor manual exchange animates this header action. Hover explains the
state, and clicking opens pending changes, errors, conflicts and retry controls.
Creating a task in an already-visible day keeps the board's horizontal position.

## Android interaction and rendering, 2026-12-07

Following Unslop polish guidance (Damir Sokolovsky, attribution below), Android
keeps the existing palettes, Manrope and illustrated covers. Glass uses cached
artwork decoded at 1024px width behind translucent columns, without live
backdrop or image-blur filters on either Android or Windows. Tablets at widths
650px and above have a button-controlled sidebar that stays open after choosing
a section. Below 900px it starts closed; phones retain a modal drawer. On short
screens the sidebar scrolls instead of overflowing. Android sidebars change width immediately to
avoid repeatedly laying out the board; the small menu glyph still animates.
Touch navigation has no menu tooltip, with its accessible label retained.
Notes dismiss focus on outside touch and provide an explicit keyboard-hide
action; formatting controls remain part of the editor's input region. The task
dialog scrolls its title and form together above the landscape keyboard.

## Product direction

Personal planning and rich-text notes in Russian. The owner approved the colorful Creative Week HTML direction with cobalt cover, apricot, mint and lilac content surfaces. This document supersedes the earlier neutral-surface proposal. The Flutter implementation is the product; HTML is a historical visual reference.

## Visual system

Manrope with bundled Cyrillic font and OFL license. Shared Material controls and outlined icons. Four-pixel spacing rhythm, large cover typography, readable secondary text and rounded working surfaces. List identity chooses card color; priority uses a flag and label independently of time. Long titles truncate after four lines with the full title available through tooltip/editor.

`appearance_catalog.dart`, `planivro_theme.dart` and `PlanivroThemeTokens` define the actual palette. The default Creative Week and thirteen illustrated appearances coordinate cover, columns, cards and readable ink in light/dark modes. Illustration assets are bundled locally and also appear behind the kanban. The glass appearance adds translucent layers over static artwork below native text. Art prompts and provenance are in `docs/reviews/theme-art-prompts-2026-12-06.md`.

## Interaction

- Android updates use one existing-style dialog, reachable from Settings and the welcome screen. A 22px update icon with an 8px theme-accent dot appears beside cloud status only for a newer compatible release; the signed-out screen carries it at top right and hides it while typing. Tapping starts the download and opens progress immediately. Show installed/available version, release notes and cancellation. Distinguish an unpublished feed, current version, failure, source permission and an opened installer; never announce installation before Android completes it. Background checks add no recurring animation, popup or system notification.
- One bottom-right circular global plus, animated task/note choices on hover or explicit keyboard/tap activation; Escape and outside click dismiss it. Reduced motion and the user motion setting are honored. Hide it while the keyboard occupies the editor.
- A single Monday–Sunday board with readable 320px desktop columns and horizontal scrolling. The current week starts at today, centered where the scroll bounds allow; other weeks start at Monday. A named weekend shortcut remains available. Phone starts with a full-width agenda and remembers explicit board selection.
- Calendar opens direct date selection for any week. Previous/next/current week remain shortcuts. Outlined day-plus controls open the task editor locked to that day.
- The global task editor exposes date/week/no-date, importance, time, daily/weekly weekday recurrence, optional end date, list, note and subtasks. Existing unsent drafts survive navigation and failed writes. Week-level tasks are discoverable through the named “Без дня” list link; there is no second weekly kanban lane.
- Status and importance filters are visible. A filter applies to data, not the existence of board day headers.
- Notes default to a master list and document on desktop, local title/content search, named filters and sorting. On a phone, selection opens the document with a back path. Preserve Quill selection, formatting, autosave, retry and draft recovery.
- Subtask state persists. Recurring checklist completion belongs to the original occurrence date, not the entire series.

## Verification

Inspect real Flutter output at 1440×900, 900×1100 and 390×844, light/dark, all illustrated appearances, large text and keyboard clearance. Review creation, day-plus, navigation, search/filter and save/retry flows. Independent review is separate from authorship; record evidence and limits without claiming customer acceptance.

Skills used: Unslop by [Damir Sokolovsky](https://heydamir.design/unslop) (CC BY 4.0), Impeccable, UI/UX Pro Max and Imagegen.

The sidebar can be hidden/restored from the desktop header and carries a coordinated gradient in every appearance; glass uses a frosted optical backdrop. The vector P/page/check mark is resolution independent.

Covers use cropped landscape details from their own illustration under a tonal gradient; the crop excludes the right-hand anime character. Controls are softly translucent with consistent heights. Active cards say “В работе”; completion uses an individually art-directed color for each of the fourteen appearances and “Выполнено”. Only the edge-to-edge status header is tinted; both states share the same calm, slightly translucent body. Completion never recolors the entire task. Navigation, current-day headers, completion strips and primary controls use low-saturation translucent surfaces with readable ink, rather than solid accent blocks. Today is marked only by its header and explicit label; day columns have no border, including glass. Cards start 16px below the header. Initial task status is All; user-selected filters remain available. Checklists start collapsed with an icon/count and open only on request, without changing data.

The borderless sidebar button uses a two-stroke native vector panel/menu morph over 420ms, synchronized with the actual navigation viewport sliding/fading away and releasing its width. Navigation remains mounted and hidden content cannot receive input or focus. Its glyph never becomes a navigation arrow. The creation circle unfolds into one clipped frosted panel over 440ms, with staggered task/note rows inside the same surface; the plus rotates into a close glyph. Dismissal contracts the panel back to the original circle. Both honor disabled motion. The appearance collection starts collapsed and its expanded gallery has a bounded scroll area. The ordinary signed-out screen is authentication; local review is a separate build policy. Priority badges use semantic red/high, amber/medium and blue/low tuned to each theme. Full labels use 14px semibold text, 20px rank glyphs and a minimum 36px badge height. Blue keeps low priority separate from completion; opaque tinted badge surfaces preserve contrast over glass. Labels wrap at large text sizes instead of truncating. Planning distinguishes no deadline, a date and a week; the repeat dialog exposes daily, weekly, monthly and yearly rules. Notes include an application-native palette and a compatibility theme/localization boundary for Quill menus. Latest evidence: `docs/reviews/detail-fixes-2026-12-06.md`. Earlier evidence remains in the preceding theme review reports.

Account profiles show an initial avatar, editable display name, email and role. Registration asks for a name or nickname; email remains the login identifier. Legacy accounts use the email local part until named. Profile edits retain the typed name on network/storage failure, and narrow action rows wrap instead of overflowing. Display names never determine account identity or permissions.
