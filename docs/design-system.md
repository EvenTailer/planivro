# Planivro interface direction

Product: personal weekly planning, tasks and writing on Windows and Android.
Character: lively, legible, approachable.
World: a working notebook with visible dates and project markers.
Moments: the weekly board, meaningful priority colors and the round add action.
Signature: a date badge and a consistent flag for each task's priority.

The blue Planivro identity remains. Neutral surfaces keep long writing sessions
readable; color belongs to priorities, project markers, selected navigation and
primary actions. No decorative gradients or fake progress data are introduced.

| Role | Color |
| --- | --- |
| Ink | `#232A34` |
| Secondary text | `#687381` |
| Primary action / selection | `#315CE7` |
| Canvas | `#F7F7F5` |
| Sidebar | `#F0F1EE` |
| Border | `#E1E5E1` |
| High priority | `#C43C46` |
| Medium priority | `#9B671A` |
| Low priority | `#26745E` |

Priority is expressed with a flag and text as well as color. No priority remains
a valid state. A project's color is independent of its tasks' priority.

The task action is a circular floating `+`, opening one modal editor from every
context. It keeps date/week/list defaults, persists an unfinished draft, and retains
input after failure. Fields are grouped by task name, schedule, priority and links.
Keyboard/back/close paths obey the same save boundary. The large inline composer
has been removed rather than merely hidden behind another layout.

Filters and sorting are visible controls beside view selection; notes have their
own content/date filters. Calendar navigation offers a directly clickable week
range and labelled previous/next actions. Kanban remains horizontally scrollable
on narrow displays, with fixed, reachable add actions above each column.

Profile access stays at the bottom of navigation. Credentials are entered in a
dedicated dialog; connection details live in collapsed settings when configured.
Identity changes block interaction until the previous editor has safely flushed.

## Compact interface revision

Desktop controls use compact density: 32px action targets, 16–20px icons, 36px
navigation rows and a 40px floating add button. Touch layouts retain larger hit
areas. The account entry is a plain navigation row; settings have their own entry.
Board headers use short dates without oversized date badges or filled add circles.
Empty weekly/undated columns are hidden; a compact weekly add/drop target preserves
planning without allocating an empty full-height panel. Columns have transparent
backgrounds and horizontal scrolling.

Adding from a day column fixes that day in the task dialog and removes the
day/week/undated selector. General creation defaults to today. Explicit unfinished
drafts retain their contents; column creation applies the selected column date.
Priorities use a compact labeled menu. Technical placeholders for unavailable
reminders and persistent-draft explanations are removed from the creation form.

Light, dark and system themes persist locally. Surfaces, text, borders and editor
controls use semantic theme colors. Priority colors have separate dark variants.
The editor toolbar scrolls horizontally instead of wrapping into a tall block.

Interaction references: [TickTick section-specific Kanban add](https://help.ticktick.com/articles/7055782353376903168)
and [Todoist Quick Add](https://www.todoist.com/help/todoist/features/use-task-quick-add-in-todoist-va4Lhpzz).
These inform context-specific defaults and progressive disclosure; the application
keeps its own Flutter components and Planivro identity.

The design workflow applies the installed Unslop skill by Damir Sokolovsky
([source](https://heydamir.design/unslop), CC BY 4.0), adapted to the existing Flutter
components and this user's explicit request for a brighter working interface.
