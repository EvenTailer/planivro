# Code audit — 6 December 2026

Scope: handwritten Flutter production code, persistence, application composition,
native configuration, tests, source-size enforcement, and the server starting point.
Expected load: personal workspaces on Windows and Android, with several accounts
and devices using one small hosted API. This is a code review, not a penetration
test or a guarantee about the hosting provider.

## Findings and corrections

1. **A committed write could be reported as failed.** The workspace previously
   wrote an entity and its outbox entry before loading its new snapshot. A failed
   snapshot read then invited a retry although the data was already durable.
   Commands that refresh now write and read their snapshot in the same transaction;
   memory is updated after commit. Draft submission retains its separate existing
   atomic submission path. Fault-injection tests cover rollback and retry.

2. **Workspace composition and policies were mixed together.** The controller
   constructed concrete SQLite repositories, selected platform paths, validated
   tasks and Quill documents, and published presentation state. Composition now
   belongs to `WorkspaceFactory`, persistence to the injected `WorkspaceStore`
   boundary and its SQLite implementation, and independent validation to the
   relevant feature's domain. The controller continues to serialize commands and
   expose committed state through ChangeNotifier.

3. **Deleting one feature secretly mutated another.** List and note repositories
   constructed a task repository to remove task relationships. The SQLite
   workspace operation now coordinates those explicitly injected repositories.
   Entity changes, relationship changes, drafts and outbox records retain their
   transaction boundaries. Feature repositories only persist their own entities.

4. **Invalid rich text could replace a readable note.** The old validator accepted
   empty embed objects that Quill could not open. Validation now checks the
   document subset supported by this editor before persistence, including
   operation and attribute types. Rejected content leaves the previous note and
   outbox unchanged. Plain text remains derived from the accepted document.

5. **A failed note save lost its retryable snapshot.** NotesView cleared its pending
   draft before awaiting storage. It now retains the failed snapshot for another
   navigation/save attempt while preserving input typed during an older write.
   A persistent failure ends the attempt instead of looping indefinitely.

6. **Long list names overflowed task cards.** Metadata now fits the available
   width, with an ellipsis and a tooltip for the full name. Regression scenarios
   cover normal and doubled text scaling.

7. **Calendar widgets rejected otherwise valid persisted dates.** Five components
   used hardcoded 2020–2100 picker bounds. The domain and all picker paths now share
   the supported 0001–9999 calendar range. Invalid writes/moves are rejected, repeat
   defaults stay within range, week navigation is bounded, and the final partial
   week has no unsupported add/drop targets. Tests open every picker path for years
   1, 1900, 2200 and 9999 and exercise dragging in the final supported week.

## Architecture decisions

- Keep the existing feature organization and ChangeNotifier. No new client state
  framework or dependency injection package is necessary for these corrections.
- Models for lists and notes belong to their feature domains. Presentation and
  policies no longer obtain them from persistence implementations.
- A workspace persistence contract represents a real transactional boundary. It
  is not a remote repository: HTTP cannot replace SQLite's offline guarantees.
- Account authentication and sync must have their own lifecycle. Do not append
  network/session ownership to the workspace facade.
- Public setters must not let callers bypass the command queue's state updates.
- A source-size check is not a SOLID check. Review responsibility and dependency
  direction in addition to the mandatory 500 physical lines per source file.

## Server and platform starting point

At the start of this audit, `server/` contained placeholder directories only.
Existing local account identifiers and outbox rows did not authenticate users or
synchronize devices. The server implementation is a separate increment following
the client corrections; its verified scope is recorded in its own documentation.

The existing outbox's local `revision` is not a server base revision. Connecting
it to an API requires an explicit migration, operation leasing, separate server
revision tracking, account enrollment and conflict handling. Uploading those
local revisions directly would produce incorrect conflict decisions.

Android's release manifest currently has no INTERNET permission. Add and verify
it when implementing native network integration; debug connectivity alone will
not demonstrate release connectivity. No network client is claimed by this audit.

## Backend implementation and independent review

After the client corrections, the team implemented the modular server API rather
than adding more placeholder directories. Its [account/owner contract](../api/auth-v1.md),
[content/sync contract](../api/sync-v1.md), and [private deployment/CLI runbook](../../server/README.md)
describe implemented behavior and outstanding native/deployment work.

Independent review and real SQL tests found and corrected these additional issues:

- Unknown login accounts originally skipped Argon2 verification. Both known and
  unknown accounts now pay the configured verification cost; no per-request dummy
  password hashing is added. Closed registration checks its gates before expensive
  hashing and rechecks them atomically before inserting an account.
- Owner content operations can begin inside an existing repeatable-read snapshot.
  Current-record, operation-receipt, reference and cascade reads now use current
  locking reads, preventing an earlier snapshot from overwriting a newer revision.
  A two-connection regression reproduces that case.
- An empty Quill attributes object could become a JSON array during normalization.
  Document parsing preserves object types and normalizes empty attributes safely.
- Cascades previously loaded every related row at once. They now process bounded
  chunks. SQL also distinguishes the valid string identifier `"null"` from JSON
  null, avoiding incorrect updates and an infinite chunk loop. A 101-task regression
  has a trigger guard so a regression fails instead of hanging the test runner.
- Content reads are bounded by bytes as well as record count, using streaming PDO
  reads before decoding; a page cannot first fetch an unbounded collection of large
  note documents into memory.

The PHP implementation uses constructor-injected database, clock and mail boundaries;
domain validation does not need PDO/HTTP. HTTP composition is tested through the
actual application factory, not just through independently created services.
No additional client state framework or third-party server package was introduced.

## Final verification

- **Flutter: 72/72 tests passed** in the final complete run;
  `flutter analyze --no-pub` reported no issues. Original persistence, migration,
  drafts, interaction and failure assertions remain covered alongside the new cases.
- **Server: 43/43 tests passed** on PHP 8.4.28 and isolated MariaDB 11.4.14, including
  real transactions, failures, ownership denial, replay revocation, owner MFA,
  recovery, cursor scope, conflicts, history, concurrency and HTTP routing.
- PHP syntax checks passed for **56 PHP files**. A separate real loopback HTTP
  process passed health, login, bearer identity, push/pull, logout/revocation and
  malformed-JSON checks, then stopped. No real emails were sent.
- The source-size guard passed for **127 handwritten source files**, with a maximum
  of **459 physical lines**. The newly added private `server/bootstrap.php` is included
  explicitly. Boundary fixtures verify bootstrap 500-pass/501-fail and generated
  650-line exemption behavior. `git diff --check` passed.
- The default 64 MiB/three-iteration Argon2 setup was exercised locally: roughly
  197 ms hashing, 189 ms real verification and 180 ms dummy verification in one
  diagnostic sample. This is not a hosting benchmark or proof of constant timing.

Detailed local logs are ignored by Git under `artifacts/solid-client-final-tests.log`,
`artifacts/server-tests-20261206.log` and `artifacts/calendar-bounds-analyze.log`.
Test-only databases, credentials, downloads and tool caches are separate from the
owner's real application data. The development tools reside on D:; the repository
stays in its original location on C:.

Native account screens, secure token storage, account switching/enrollment and
client synchronization are still required. The API has not been deployed to the
hosting account. Real mail delivery, hosting TLS/document-root configuration,
Oracle MySQL and physical Android behavior were not tested. Full-system backup
recovery, retention/quotas, notifications and signed online updates are not delivered
by this increment. No production penetration/load-test certification is claimed.
Native packages were not rebuilt and the owner's running app was not restarted.
