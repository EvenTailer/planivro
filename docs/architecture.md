# Planivro architecture

Status: Flutter account workspaces now synchronize tasks, lists, rich-text notes and recurrence exceptions with the PHP API. User builds use `https://api.gramilya.xyz/v1`; the owner deployed the API and verified account access there. Local two-device HTTP tests cover offline edits, durable retry, conflicts, deletion and isolation. Physical Android verification remains outstanding. See [sync protocol](api/sync-v1.md) and [server setup](../server/README.md).

Implementation and review must follow [engineering-rules.md](engineering-rules.md), including the mandatory 500-line ceiling for handwritten source files and responsibility-based decomposition.

## Scope

Planivro is a Windows and Android application for personal tasks, weekly planning, notes, ideas, and scripts. It must support registration, sign-in, multiple users, offline editing, later synchronization, reminders, and updates over the internet. Each account has separate personal data and can use multiple devices. The design is not limited to two accounts; capacity depends on hosting resources.

Two initial roles are `user` and `owner`. The system owner has full application-level access to accounts, personal content, recovery, and system administration. Shared family or team workspaces are outside the initial scope.

The repository contains the Flutter client, modular PHP API, MySQL migrations and documentation. The client uses SQLite locally. The server targets MySQL-compatible InnoDB hosting; local integration checks use an isolated MariaDB database. Public registration is disabled until the deployment and configured owner-authentication prerequisites have been satisfied.

## Client organization

```text
app/
  lib/
    app/                         bootstrap, routing, themes, dependency wiring
    features/
      auth/
        presentation/            registration, sign-in, recovery, account switch
        data/                    authentication repository, session lifecycle
      administration/
        presentation/            owner-only account, content, recovery controls
        data/                    owner API access, explicit target-user context
      tasks/
        presentation/            task screens, components, controllers
        data/                    task repository, persistence mapping
        domain/                  task, draft and recurrence rules
      lists/
        presentation/            list creation, naming and deletion actions
        data/                    list repository and persistence mapping
      notes/
        presentation/            note screens, editor, controllers
        data/                    note repository, persistence mapping
      search/
        presentation/            search screen and state
        data/                    local queries across tasks and notes
      settings/
        presentation/            settings screens and state
        data/                    preferences persistence
      updates/
        domain/                  release validation and delivery contracts
        data/                    HTTPS feed/download and native Android bridge
        presentation/            explicit check/download/install flow
    core/
      database/                  SQLite connection, schema, migrations
      sync/                      durable outbox and synchronization protocol
      network/                   API transport and session handling
      security/                  platform-secure credentials and local access
      notifications/             Android and Windows notification adapters
    shared/
      ui/                        reusable, feature-independent UI components
  test/                          meaningful logic and integration tests
```

Today, Week, Upcoming, lists, and kanban are views of tasks, not separate feature modules. Ideas and scripts initially belong to notes. A task may reference a note without duplicating its content.

The local client uses Flutter, ChangeNotifier and SQLite through Drift. Controllers are injected and scoped to the workspace; this iteration keeps the existing state mechanism without adding another framework dependency.

## Dependencies and ownership

- `app` composes features and infrastructure and owns routing and themes.
- Feature presentation calls controllers and repositories; widgets do not call HTTP or execute SQL directly.
- Feature data owns entity-specific operations and uses shared database infrastructure.
- `core` and `shared/ui` do not import feature presentation. Shared UI components do not own persistence or synchronization.
- Cross-feature access uses explicit data contracts or queries, not imports of another feature's widgets or controllers. Search can read task and note data without taking ownership of their writes.
- `core/sync` coordinates transport and transactional application of changes. Entity mapping is supplied through explicit data handlers wired by `app`.
- `auth` owns account and session lifecycle; network and sync consume the active session without importing sign-in widgets. `core/security` stores credentials through platform-secure APIs. UI role checks control navigation only; server authorization is mandatory.
- `administration` uses explicit owner endpoints and target-user context. It does not sign in as another user or replace the owner's active personal account.
- Database schema and migrations are coordinated centrally. Repositories own operations for their entities.
- Add `domain/` inside a feature only when independent business rules justify it, such as recurrence rules. Do not add empty domain layers in advance.

## Local UI implementation boundaries

- `app/planivro_app.dart` composes features, routes between sections and flushes pending edits before navigation, backgrounding and exit. `app/workspace_sidebar.dart` renders navigation through callbacks and owns no persistence.
- `shared/ui/planivro_colors.dart` owns reusable design tokens. Feature and shared widgets do not import application theme implementation.
- Task presentation uses `TasksView`, `TaskFilters`, `WeekNavigation`, `WeekBoard`, `WeekList`, `TaskCard`, the modal task editor, `TaskScheduleFields`, `TaskPriorityPicker` and `TaskRepeatDialog`. The circular add action opens the same editor from every context. Unsent input stays in an account-scoped `TaskDraft`. Independent `TaskQuery` and `NoteQuery` rules own filtering/ordering. UI calls workspace commands and never executes SQL.
- `tasks/domain/task_draft.dart` models unsent input separately from a task. `tasks/data/task_draft_repository.dart` maps it to local storage. It includes title, schedule, date, list, time, recurrence and whether the user explicitly edited the draft. New view defaults may replace untouched defaults, but may not replace a title or explicitly chosen parameters.
- SQLite schema 2 adds an account-scoped `task_drafts` table through an additive migration from schema 1. Drafts are local metadata, not content changes: saving a draft does not create a task or outbox operation. Task submission, its outbox entry and clearing the submitted draft are one transaction. Failed writes retain the draft; a newer edit queued during submission is preserved. Submission returns the committed normalized task without a fallible post-commit reload that could falsely invite a duplicate retry.
- `app/workspace/workspace_controller.dart` serializes writes and exposes a flush boundary through an injected `WorkspaceStore`. `WorkspaceFactory` owns platform paths and repository composition, while `SqliteWorkspaceStore` coordinates transactional cross-feature persistence. Task and rich-text rules live in feature domains. Commands read their next snapshot before the write transaction commits, preventing post-commit read failures from inviting duplicate retries. Draft-only saves do not reload all content. Navigation and exit cancel on an unrecovered persistence failure. View mode and week selection use account/context-scoped PageStorage; they are distinct from durable draft content.
- `notes/presentation/note_formatting_toolbar.dart` owns labelled formatting controls over Quill. The notes screen owns editor focus/scroll lifetime and coordinates autosave through the controller. `lists/presentation/list_actions.dart` reuses one confirmation flow for named and menu-based deletion actions.

Widget checks run against isolated databases. A test helper pumps UI callbacks while real SQLite work completes with a bounded wait; production scheduling is not changed to accommodate fake-clock tests.

Tablet navigation at widths >=650 uses a persistent, button-controlled sidebar;
navigation does not close it. At 650–899 it starts closed and an explicit toggle
choice survives layout/keyboard changes. Short sidebars scroll; planning content
uses a larger minimum height when narrowed so the day headers remain usable
above a keyboard. Phones retain the modal drawer.

Glass board/sidebar material uses a shared, cached 1024px artwork decode with
translucent surfaces, not per-column BackdropFilter or full-board ImageFiltered
blur. The wallpaper remains in its own repaint boundary. Task text and controls
remain normal native widgets; source artwork is unchanged.

SQLite schema 4 adds account-scoped local order for kanban columns. Dragging
within a day records occurrence keys for that day, so recurring instances can
have different positions. Date sorting uses these positions within each day.
SQLite schema 5 introduces independent, synchronized day orders. They use the
outbox without modifying task records and are exchanged in a separate feed
with its own cursor. After a full pull, existing local orders are queued only
for days with no shared order yet.

## Offline-first data flow

```text
UI -> controller -> repository -> local SQLite
                                      |
                                durable outbox
                                      |
                              sync -> HTTPS API -> MySQL
```

Screens observe local data. A local mutation and its outbox operation must be committed in one transaction. Saving must not depend on network availability.

The server validates the authenticated account, current account status, authorization, and input. It derives the personal data scope from the authenticated session, not a client-supplied user ID. Record writes, conflict checks, and server change-log entries must be atomic. Repeated operation IDs must not create duplicates. Use an ordered, paginated server change feed with a cursor; do not rely on device timestamps for ordering. Outbox operations, idempotency keys, cursors, and server responses are bound to an account; another account's cursor or operation cannot grant access or acknowledge pending work.

Incoming changes and the local cursor are committed together. Incoming data must not silently overwrite pending local edits. Record revisions detect conflicts; the initial safe policy preserves both versions of conflicting note text. Deletions use tombstones and a recovery policy for devices returning after change-log retention expires.

Sync runs on launch, resume, local changes, connectivity recovery, and explicit retry. Background execution is subject to OS restrictions. Network failures leave local editing available and pending changes durable.

The owner's normal sync feed contains their own personal data. Cross-user administration is online-only and separately authorized and audited; it does not automatically download every user's data into the owner's personal database. Owner edits and restores retain the target record's `user_id`, use normal revision/conflict rules, and enter that user's change feed atomically so their devices receive the change. Pending edits on those devices may conflict and must not be silently discarded.

## Accounts, authentication, and access

Registration creates a `user` account using an email address and password. Sign-in, initial device enrollment, email verification, password recovery, session refresh, and owner actions require connectivity. Implement email verification and recovery with a configured mail provider before enabling public registration; verify mail delivery on the hosting account. Email identity must have a documented normalization rule and a server-side uniqueness constraint. Public registration can be enabled or disabled by the owner.

Use PHP's password hashing and verification APIs with a supported adaptive hashing algorithm selected and benchmarked for the host. Never store or expose plaintext passwords or provide password retrieval to the owner. Apply login, registration, and recovery rate limits; avoid responses that disclose whether a recovery email exists. Verification and reset tokens are random, expiring, single-use, stored as hashes, and excluded from logs.

Start with revocable server-side sessions and opaque bearer tokens over HTTPS. Store token hashes and device/session metadata on the server, and credentials in platform-secure storage on the client. Define session expiry, refresh-token rotation with replay detection, logout, device revocation, and password-reset revocation before implementation. Do not put reusable owner credentials in the application binary. Sensitive owner operations require recent reauthentication; owner MFA is currently optional (`PLANIVRO_OWNER_MFA_REQUIRED=0`) by explicit product-owner choice; enabling the hosting policy requires enrollment. Existing confirmed MFA continues to be enforced.

| Capability | `user` | `owner` |
| --- | --- | --- |
| Personal tasks, notes, lists, search, sync, export, and trash restore | Own account only | Own account normally |
| Read, edit, delete, export, and restore another account's content | Denied | Allowed through audited administration |
| Create/invite, inspect, block/unblock accounts and initiate access recovery | Own profile/recovery only | All accounts |
| Revoke device sessions | Own sessions | Any account's sessions |
| Assign roles and control registration/system settings | Denied | Allowed |
| Initiate and manage backups and system recovery | Denied | Allowed through protected recovery operations |
| Read existing passwords, tokens, or signing secrets | Denied | Denied; reset/revoke instead |

The role is stored and enforced by the server. Public registration always assigns `user`; client-provided roles, status changes, and privilege-bearing fields are rejected. Apply deny-by-default authorization to every API operation, including sync, search, exports, trash, and recovery. Centralize role and record-scope policy in `server/src/authorization`; do not rely on hidden controls or unguessable record IDs. A blocked account or revoked session cannot access the API, including its sync endpoints.

Create the first owner through a protected server-side bootstrap/provisioning procedure, never by making the first public signup owner. No hardcoded personal email or special account ID belongs in authorization logic. Owner grants and revocations require current owner authorization and an audit record. Protect the last active owner from accidental blocking, deletion, or demotion. Document an out-of-band owner recovery procedure requiring hosting/server control so an account lockout does not permanently remove administration.

Full access is application-level control. It does not grant OS, database-console, GitHub, or release-signing credentials through the app. Notify users that the system owner can access their content. HTTPS and storage/backup encryption are required protections, but end-to-end encryption that hides content from the server owner is incompatible with this agreed access model.

## Offline identity and account isolation

After a successful online sign-in, an enrolled device can work offline with that account's previously synchronized data and new local changes. Offline access is local access to existing data, not a fresh server authentication. A new installation cannot register or enroll a new account without a connection.

Use a separate local database and sync state per account, with `user_id` retained for server-side scope validation. Isolate local search indexes, note history, drafts, attachments when added, notification IDs, and outboxes as well. Global UI preferences may remain device-wide. Account lists on a device must never expose other users' passwords or server-wide account directories.

On logout or account switch, stop the old account's sync, detach database observers, clear rendered data, remove its active tokens, and reconcile notifications. In-flight responses carry the initiating account/session context and cannot be applied to the next account. Preserve unsent work in that account's protected local store rather than deleting it or submitting it as the next user. Reopening a signed-out account requires online sign-in; any future offline local unlock needs a separately designed device-security policy.

Revocation, blocking, and role changes take effect immediately for subsequent server requests. A disconnected device cannot discover them until reconnecting, and remote controls cannot erase content that has already been copied. On reconnect, revalidate access before sync; retain pending data without uploading when access is denied and show an actionable sign-in/access state. Never allow offline owner administration based on a cached role.

## Data decisions to preserve

- Generate stable IDs offline and associate personal records with `user_id` (the data owner), independently of the `owner` system role. The actor performing an administrative change may be a different user.
- Store planning dates separately from deadlines and reminder timestamps.
- Distinguish date-only values from exact instants and timezone-aware schedules.
- Store rich-text notes as versioned Quill Delta JSON with stable identity independent of title. Maintain derived plain text for search/previews; it must not replace the formatted source. Markdown is an optional future export/import format, not the primary editor model after the owner's Word-like formatting requirement.
- Represent unscheduled, day, and week-level planning explicitly. A week-level task is one item for that week, not seven daily duplicates. Generate recurring day occurrences only within a requested finite date window, with stable occurrence identities, independent completion/move exceptions, and an inclusive optional end date.
- Represent task-note relationships explicitly.
- Keep local database version, API protocol version, and application version separate.
- Store device-only preferences separately from synchronized user data.
- Keep credentials in platform-secure storage, not normal settings or Git.

The local SQLite schema is implemented and versioned in `core/database`. The server schema and API contract must be designed before server persistence and synchronization implementation. Required server entities include users (identity, password hash, role, status), per-device sessions and refresh credentials, verification/reset token hashes, account-scoped personal records and sync state, and administrative audit events. Tokens and password hashes are server-only and never part of content synchronization.

## Server organization

```text
server/
  public/                        only web-accessible entry point
  src/
    auth/                        registration, verification, sign-in, recovery, sessions
    users/                       account identity, profile, role, status persistence
    authorization/               shared role and record-scope policies
    administration/              owner account/content operations and recovery workflows
    audit/                       protected administrative/security event recording
    tasks/                       task validation and persistence
    notes/                       note validation and persistence
    sync/                        operation handling and change feed
  migrations/                    versioned MySQL schema changes
  tests/                         API and persistence verification
```

Use a single modular API. Keep application configuration, secrets, and private storage outside `public`. Hosting PHP/MySQL versions, extensions, resource limits, and document-root configuration still need practical verification.

## Week and month summaries

Summaries count finished tasks by the calendar day their completion was
recorded. A repeating task contributes one completion per recorded occurrence.
Changing a planned date does not change its completion date. Reopening,
deleting, or cancelling an item removes it from the current totals. The
application leaves historical completions without a known date unassigned.
Open items are grouped by their planned date. A week-level item belongs to
the period containing that week's Monday.

The day is committed with the task or occurrence and its outbox operation.
The account-scoped API capability and compatibility behavior are documented in
[sync v1](api/sync-v1.md#completion-dates).

## Platform boundaries and delivery

Task reminders use the existing UTC `reminderAt` field in sync. The editor
offers a local time for a non-repeating task assigned to a day. Moving the
task to a different day moves its reminder to the same local hour. Removing
the day or enabling recurrence clears the reminder. Completing or deleting a
task cancels its reminder. Equal times share one generic notification.

Each device reconciles committed local and incoming sync changes with its OS
schedule at startup and while open. Leaving an account clears its scheduled
notifications on that device. Closing the application leaves the schedule
with the OS. The device registers the active account's schedule and shows
generic app text. Android uses AlarmManager and restores future reminders after
restart or upgrade. Without exact-alarm access its notifications can arrive
later. Windows uses scheduled system notifications under its Start menu
application identity. System settings and the device's availability affect
delivery. A device that was closed during an edit on another device updates
its local schedule when it next opens and synchronizes.

Updates use signed platform packages and persistent application identity. Keep user data outside install directories. Test migrations and preserve unsent changes across upgrades. Support a documented range of client/API versions so devices can update at different times.

Android 0.1.5+6 implements explicit feed checks and bounded, cancellable APK
downloads. The native bridge checks cache path, size/hash, package, version and
signer identity before opening Android's installer. Pending workspace edits are
flushed first. Settings and the signed-out screen expose the same controller.
The static hosting feed needs publication; opening the installer does not prove
installation. See [release procedure](release/android-updates.md). Windows
internet delivery remains outside this increment.

Android 0.1.7+8 adds `AndroidUpdateMonitor`, owned by bootstrap, for foreground
startup/poll/resume checks. It manages lifecycle/throttling separately from the
download controller. `AndroidUpdateButton` observes that controller and appears
only for a newer compatible release; a tap immediately starts the existing
verified download, draft flush and system-installer handoff. The same action
is injected into workspace chrome and the welcome screen. Automatic checks
never download or present dialogs; Settings retains the explicit check path.

Backups and export are separate from sync. Verify restoration. Choose the supported Windows and Android versions, release signing, backup retention, and update distribution during platform setup.

## Owner audit and recovery

Record privileged access to another user's content, administrative mutations, role/status changes, session revocations, and backup/recovery operations. Record the authenticated actor, target user/resource, action, timestamp, request ID, and outcome. Keep content versions in dedicated history, not in general logs; never log passwords or bearer/reset tokens. Users cannot modify or view other users' audit records. Owner access is read-only for the application audit trail; it has no ordinary edit/delete endpoint. This is not a claim of tamper-proof storage against a hosting administrator.

Distinguish account access recovery, restoration of a deleted record/version, and full system backup recovery. Password reset does not retrieve the old password or transfer data to another account. Record recovery is available only within documented history/backup retention; permanent data loss cannot be reversed without a surviving copy.

Full backup recovery is an online maintenance operation controlled by the owner through a protected workflow or hosting procedure, not arbitrary database-file upload into normal sync. Take a pre-restore snapshot, retain recovery audit evidence outside the rollback scope, verify ownership and integrity, revoke restored sessions/reset tokens, and reconcile roles with the current authorized recovery operator. Increase a sync generation/epoch so devices from before the restore perform controlled reconciliation instead of silently replaying stale cursors or resurrecting records. Preserve their pending work for review and conflict handling. Test restoration independently of routine sync and document recovery when the owner cannot sign in.

## Documentation and verification

- `docs/api/`: versioned API contract and synchronization examples.
- `docs/release/`: signing, packaging, update, and recovery procedures.
- `app/test/`: offline persistence, conflicts, sync retry, dates, migrations, account switching with unsent work/in-flight responses, and account-specific search/notifications as implemented.
- `server/tests/`: cross-account access denial, registration privilege escalation, blocked/revoked sessions, reset-token replay/expiry, owner permissions/audit, last-owner protection, idempotency scope, transactional writes, and change-feed pagination as implemented.
- Recovery checks: owner edits/restores reach the correct user's devices; restoring a backup invalidates stale sessions/cursors and preserves pending offline work for reconciliation.

## Security references

- [OWASP Authorization Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Authorization_Cheat_Sheet.html): deny by default and validate permissions on every request.
- [OWASP Forgot Password Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Forgot_Password_Cheat_Sheet.html): account recovery and single-use expiring tokens.
- [PHP password hashing APIs](https://www.php.net/manual/en/faq.passwords.php): hash and verify passwords without plaintext storage.

The native increment starts with a genuine local workspace, SQLite persistence, pending operation records, tasks, editable lists, rich-text notes, and a continuous seven-day board. It must not present local workspace selection as real registration or owner security. Production account enrollment and synchronization will connect through the boundaries above.


## Creative Week UI and checklist persistence

The shell owns the single global creation menu; task screens own contextual day creation only. `PlanivroThemeTokens` coordinates cover, column and card appearance; `SettingsController` persists versioned mode/appearance/motion settings after successful writes. Presentation widgets receive controllers and do not own SQL or transport.

`TaskSubtask` is a domain value with stable ID, title and completion. Tasks and drafts contain optional checklist arrays. Old payloads default to an empty list without changing SQLite schema 2. Ordinary completion is task state; recurring completion is an optional `completedSubtaskIds` set on the exception identified by original occurrence date. Workspace/store transactions preserve outbox consistency, account isolation and unrelated move/completion exceptions. The server validates checklist IDs, titles and membership, and prunes removed checklist IDs transactionally when templates change.

A fixed-day editor normalizes recovered weekly draft recurrence to include the selected weekday and an inclusive end date no earlier than that day; the remaining draft fields are retained.

## Authenticated startup policy

`AccountWorkspaceController` denies unauthenticated local workspace creation by default. With no valid workspace identity it detaches/flushes the old store and settles with no workspace. `WorkspaceAccessGate` mounts the existing account form as the startup screen; its embedded entry has no close/back path to data. Unfinished MFA and reauthentication-required states remain gated. Existing saved-session offline semantics and server authentication/authorization remain in effect.

`PLANIVRO_LOCAL_REVIEW` only works in debug builds together with `PLANIVRO_DEVELOPER_TOOLS=true`. Release/profile builds ignore both it and alternate API URLs. Runtime `--review-database` only selects an isolated database path and cannot enable guest access. Developer options do not identify the owner or grant server privileges.

Local workspace access is separate from permission to call the API. An enrolled
session remains usable locally without connectivity, including an expired access
token or an interrupted single-use refresh. Requests first probe the server;
only an actual 401 starts rotation. Ambiguous refresh results retain their
durable pending marker and cannot replay the credential. They require online
sign-in to resume sync, while the same account's local tasks, notes, drafts and
outbox remain accessible across restarts. Invalid profile replies cannot replace
cached identity or block local startup. Confirmed revocation/blocking, explicit
logout, an unreadable vault and incomplete MFA still deny workspace access.

## Client synchronization

`core/sync` owns durable leasing, push/pull orchestration, server snapshots,
conflicts and transactional cursor application. It consumes an injected request
function and record validator, without importing widgets or feature models.
`WorkspaceSyncController` composes it with the authenticated request lifecycle,
active workspace, draft flush boundary, polling and resume events. Sync stops
before a retiring account database closes, and late replies cannot cross account
boundaries. `workspace_sync_codec.dart` validates feature data at that boundary.

SQLite schema 3 adds server metadata, conflict snapshots, cursors and immutable
outbox envelopes. A local edit captures the last known server revision; subsequent
queued snapshots depend on their predecessor acknowledgement. Pulls do not
rebase pending edits or overwrite them. Acknowledging an older local snapshot
does not replace a newer local edit. Remote writes do not enqueue local changes.
The authenticated workspace's existing records/outbox participate in initial
exchange; anonymous data migration requires a separate explicit user flow.
