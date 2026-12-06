# Local interface and account integration, 2026-12-06

This change is for local Windows testing. Nothing is deployed to hosting.

## Delivered

- A round floating task button opens the shared task modal. The large inline composer is removed.
- Weekly tasks occupy a normal horizontally scrolling board column. Day headers keep their add actions visible independently of task count.
- The week selector opens a calendar and retains adjacent previous/next controls.
- Task priorities persist through drafts, SQLite, editing and server validation, with color and text labels.
- Task filters and sorting cover status, priority, list, schedule and date. Notes have content/date filters and sorting.
- Profile screens connect registration, email verification, recovery, login, MFA, device sessions and logout to the local API.
- Secure credentials and separate account databases preserve guest data, pending note edits, drafts and outbox entries across account changes.

## Verification

- Flutter analysis: no issues.
- Flutter suite: 113 passed; the optional screenshot-rendering test is skipped in the normal suite and passed separately.
- The suite includes real HTTP login/logout and separate SQLite workspaces for two development users, using the local API.
- PHP/MariaDB: 45 tests passed; PHP syntax checks passed.
- Source size: 169 handwritten files passed the 500-line ceiling; the largest has 466 lines.
- Rendered production Flutter widgets were inspected at desktop and compact widths, including task and profile dialogs and the note editor.
- Local services were stopped and restarted without resetting development accounts or data.
- Windows release `ui-account-preview` built successfully, including the native secure-storage plugin and runtime data.

## Remaining boundaries

Client content synchronization, system reminders, internet updates and the complete owner administration UI remain separate work. Account login does not upload task or note content. Physical Android hardware and its secure-storage plugin have not been checked in this increment. Native secure-storage behavior is not established by widget tests with a fake vault.

See [local development](../local-development.md) for service controls, test-account files and Windows launch settings.
