# Planivro architecture

Status: agreed direction; initial directory skeleton, not an implemented system.

## Scope

Planivro is a personal Windows and Android application for tasks, weekly planning, notes, ideas, and scripts. It must support offline editing, later synchronization, reminders, and updates over the internet. The first release serves one owner across multiple devices.

The repository contains one Flutter client, one modular PHP API, and documentation. The planned storage is SQLite on devices and MySQL on the existing hosting account.

## Client organization

```text
app/
  lib/
    app/                         bootstrap, routing, themes, dependency wiring
    features/
      tasks/
        presentation/            task screens, components, controllers
        data/                    task repository, persistence mapping
      notes/
        presentation/            note screens, editor, controllers
        data/                    note repository, persistence mapping
      search/
        presentation/            search screen and state
        data/                    local queries across tasks and notes
      settings/
        presentation/            settings screens and state
        data/                    preferences persistence
    core/
      database/                  SQLite connection, schema, migrations
      sync/                      durable outbox and synchronization protocol
      network/                   API transport and session handling
      notifications/             Android and Windows notification adapters
      updates/                   platform-specific update delivery
    shared/
      ui/                        reusable, feature-independent UI components
  test/                          meaningful logic and integration tests
```

Today, Week, Upcoming, lists, and kanban are views of tasks, not separate feature modules. Ideas and scripts initially belong to notes. A task may reference a note without duplicating its content.

The intended client libraries are Flutter, Riverpod, and SQLite through Drift. Confirm compatible versions when the runnable application is initialized.

## Dependencies and ownership

- `app` composes features and infrastructure and owns routing and themes.
- Feature presentation calls controllers and repositories; widgets do not call HTTP or execute SQL directly.
- Feature data owns entity-specific operations and uses shared database infrastructure.
- `core` and `shared/ui` do not import feature presentation. Shared UI components do not own persistence or synchronization.
- Cross-feature access uses explicit data contracts or queries, not imports of another feature's widgets or controllers. Search can read task and note data without taking ownership of their writes.
- `core/sync` coordinates transport and transactional application of changes. Entity mapping is supplied through explicit data handlers wired by `app`.
- Database schema and migrations are coordinated centrally. Repositories own operations for their entities.
- Add `domain/` inside a feature only when independent business rules justify it, such as recurrence rules. Do not add empty domain layers in advance.

## Offline-first data flow

```text
UI -> controller -> repository -> local SQLite
                                      |
                                durable outbox
                                      |
                              sync -> HTTPS API -> MySQL
```

Screens observe local data. A local mutation and its outbox operation must be committed in one transaction. Saving must not depend on network availability.

The server validates ownership and input. Record writes, conflict checks, and server change-log entries must be atomic. Repeated operation IDs must not create duplicates. Use an ordered, paginated server change feed with a cursor; do not rely on device timestamps for ordering.

Incoming changes and the local cursor are committed together. Incoming data must not silently overwrite pending local edits. Record revisions detect conflicts; the initial safe policy preserves both versions of conflicting note text. Deletions use tombstones and a recovery policy for devices returning after change-log retention expires.

Sync runs on launch, resume, local changes, connectivity recovery, and explicit retry. Background execution is subject to OS restrictions. Network failures leave local editing available and pending changes durable.

## Data decisions to preserve

- Generate stable IDs offline and associate server records with their owner.
- Store planning dates separately from deadlines and reminder timestamps.
- Distinguish date-only values from exact instants and timezone-aware schedules.
- Store notes as Markdown with stable identity independent of title.
- Represent task-note relationships explicitly.
- Keep local database version, API protocol version, and application version separate.
- Store device-only preferences separately from synchronized user data.
- Keep credentials in platform-secure storage, not normal settings or Git.

The concrete schema and API contract will be designed before persistence and synchronization implementation. End-to-end encryption is not part of this baseline; decide whether it is required before implementing server content storage and sync.

## Server organization

```text
server/
  public/                        only web-accessible entry point
  src/
    auth/                        account sessions and device access
    tasks/                       task validation and persistence
    notes/                       note validation and persistence
    sync/                        operation handling and change feed
  migrations/                    versioned MySQL schema changes
  tests/                         API and persistence verification
```

Use a single modular API. Keep application configuration, secrets, and private storage outside `public`. Hosting PHP/MySQL versions, extensions, resource limits, and document-root configuration still need practical verification.

## Platform boundaries and delivery

Notifications use local system scheduling, reconciled with persisted reminders after edits and app startup. Verify Android permissions and restart behavior and Windows scheduling on real devices.

Updates use signed platform packages and persistent application identity. Keep user data outside install directories. Test migrations and preserve unsent changes across upgrades. Support a documented range of client/API versions so devices can update at different times.

Backups and export are separate from sync. Verify restoration. Choose the supported Windows and Android versions, release signing, backup retention, and update distribution during platform setup.

## Documentation and verification

- `docs/api/`: versioned API contract and synchronization examples.
- `docs/release/`: signing, packaging, update, and recovery procedures.
- `app/test/`: offline persistence, conflicts, sync retry, dates, and migrations as implemented.
- `server/tests/`: authorization, idempotency, transactional writes, and change-feed pagination as implemented.

The initial skeleton adds no application logic, framework-generated platform projects, dependencies, or CI commands that cannot yet run.
