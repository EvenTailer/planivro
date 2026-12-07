# Account content synchronization

The Flutter client now connects account-scoped tasks, lists, rich-text notes and
recurrence exceptions to the existing PHP push/change-feed protocol. Priority,
checklists, note/list references, recurrence, completion, colors and deletions
travel with the content. No hosted PHP source update is needed for this client
increment; the API already implements the required protocol.

## Persistence and lifecycle

- SQLite schema 3 preserves existing records, account IDs, drafts and outbox rows.
  It adds server snapshots, cursors, conflicts, captured base revisions and leased
  envelopes. Local revisions are never submitted as server base revisions.
- Each envelope becomes immutable before its first HTTP attempt. Acknowledgement
  removes only its own operation and advances the next local snapshot's base.
  A lost response or acknowledgement failure leaves that envelope retryable.
- Incoming changes and cursor commit together. Pending local records are not
  overwritten or silently rebased onto newly pulled server revisions. Remote
  writes do not create new outbox operations.
- Conflicts preserve both versions. The cloud action shows local/server content
  and explicit choices. Choosing local creates a new operation; choosing server
  discards that entity's pending snapshots only after the user's choice. A stale
  displayed server version is checked before resolution. Validation failures
  isolate the record for editing/retry instead of blocking unrelated content.
- Authenticated requests reuse token refresh and account epoch checks. Sync stops
  before an old workspace closes; replies from it cannot populate a new account.
  UI drafts are flushed before incoming writes, and clean note editors reload
  changed remote content.
- Activation, committed edits, resume, a 20-second foreground poll and manual
  retry trigger exchange. Existing authenticated offline access is preserved.
  The header uses the existing theme and a quiet cloud action; the status and
  conflict dialog was reviewed at desktop and mobile widths using Unslop polish
  guidance (attribution remains in DESIGN.md).

## Verification

- Real PHP 8.4/MariaDB HTTP test with independent Windows/tablet-named SQLite
  files: list color, a large formatted note (response above 256 KiB), task
  priority/references, recurring checklist completion, offline writes, concurrent
  edits with both conflict choices, durable retry after a lost response and disk
  reopen, deletion and relationship cleanup, and foreign-account isolation.
  Passed twice, including the final large-note scenario.
- Persistence tests cover transaction/cursor rollback, immutable lease recovery,
  captured base revision, preserving a later local edit on acknowledgement, and
  rejected content correction without blocking unrelated writes.
- A lifecycle test logs out and switches accounts while a response is held in
  flight; no old content is applied to the new account.
- Existing draft migration checks now verify schema 3. Existing authentication,
  workspace transactions and drafts remain covered by the test suite.
- Full suite before the final lifecycle/status fixtures: 172 passed, four skipped,
  two failures in the previously failing kanban scroll tests
  (`sidebar_board_position_test.dart`, `tasks_board_layout_test.dart`). The full
  suite is not reported as passing. Focused sync/lifecycle/auth checks pass.
- Status/conflict UI rendered and inspected at 1000×900 and 390×844 with Manrope
  and Material icons. A fake-async fixture cleanup initially hung after rendering;
  cleanup was corrected and the widget test passes.
- Windows Release `m-sync/runner/Release` built without developer flags. It was
  launched with the existing production account. The cloud dialog showed a
  completed exchange with zero pending operations against the hosted API;
  manual retry was exercised without modifying owner content.

## Remaining limits

No physical tablet is connected. The two-device HTTP test uses two actual SQLite
files and the real local server, not Android hardware. An updated Android build,
stable release signing and installation/update checks on the intended tablet
remain necessary before distribution. There is no promise of OS background sync
while the app is suspended or closed. Anonymous review data is not silently
imported into a signed-in account. A server recovery epoch change safely stops
exchange with pending edits retained; automated backup-restore reconciliation
and production registration/mail enablement remain separate work.
