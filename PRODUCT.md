# Planivro

Planivro is a Russian-language personal planning workspace for Windows and Android. People organize tasks by day, week and list, and keep rich-text notes, ideas and scripts beside their work.

The main task is to see a manageable plan, add or adjust work quickly, and return to writing without losing changes. This is a frequently used working interface, not a marketing surface. Real task titles, dates, priorities and note content lead the screen.

Local tasks, drafts, lists and notes work offline. Account access and server administration exist, but client content synchronization is not connected. UI copy must not imply that local saves are cloud synchronization. Account separation, pending writes and recovery behavior must survive visual changes.

Desktop supports a spacious weekly board and keyboard interaction. Phones need full-width readable content and touch controls. Both light and dark appearances are supported. The native application currently has no web target; browser mockups cannot verify its persistence or platform behavior.

The engineering authority remains `AGENTS.md`, `docs/architecture.md`, `docs/engineering-rules.md` and `docs/development.md`.

Ordinary builds start at authentication and open account-scoped data only after a valid session. The owner's unauthenticated testing uses a separate, visibly labelled local-review build; it is not the public guest flow. Existing authenticated offline access follows the saved-session policy.
