# Content and synchronization API v1

Flutter now connects this protocol to authenticated account workspaces. SQLite
schema 3 separates local revisions from server revisions, captures each pending
chain's base revision, and durably leases an immutable wire operation before
upload. Received records and the change cursor commit together. Existing account
outbox entries migrate with creation bases; anonymous/local-review content is not
silently imported into an account.

The client synchronizes on authenticated workspace activation, committed edits,
app resume, a foreground 20-second poll, and manual retry. A pass sends at most
100 operations; it continues pending work in a subsequent pass. It does not
promise OS background delivery while Android is suspended or the app is closed.
Conflicting records remain local and retain the remote snapshot; the user can
choose the device or server version through the cloud action in the header.
Content-validation failures isolate the affected record for correction instead
of dropping the queue. `resync_required` stops exchange and preserves pending
changes; restoring a server backup still requires controlled reconciliation.

All personal requests use the identity authenticated by the server. A user ID in
a request body cannot select another account. Owner administration has separate
routes, an explicit target account, current owner/MFA/re-authentication checks and
an audit entry. The owner's personal feed never includes that target's content.

## Push

`POST /v1/sync/push` accepts an object containing `operations`. A batch contains
1–100 operations and at most 2 MiB of serialized operation data. Every envelope
is validated before the first write. Individual operations commit independently:
if a later content validation or storage error aborts the request, retry the same
batch with its original operation IDs. Already committed operations return their
original results without creating another revision or change event.

```json
{
  "operations": [{
    "operationId": "client-generated-stable-operation-id",
    "entity": "task",
    "id": "client-generated-record-id",
    "baseRevision": 0,
    "deleted": false,
    "data": {
      "id": "client-generated-record-id",
      "title": "Write the first scene",
      "schedule": "week",
      "plannedDate": "2026-12-07",
      "recurrence": {"frequency": "none", "weekdays": [], "until": null},
      "completed": false,
      "listId": null,
      "noteId": null,
      "scheduledTime": null,
      "reminderAt": null
    }
  }]
}
```

`entity` is `task`, `list`, `note`, or `occurrence`. Ordinary IDs and operation IDs
contain 1–80 ASCII letters, digits, underscores or hyphens. Occurrence IDs are
`<task-id>@<original-YYYY-MM-DD>`. IDs are unique within an account and entity
kind. An operation ID is unique across that account's content types.

`baseRevision` is the last accepted **server** revision, or zero for creation.
The existing Flutter outbox's local revision is a different value. The server
increments revisions and orders its change feed independently of device clocks.
Client `updatedAt` values may be supplied but do not control ordering; accepted
task and note content receives the server's UTC timestamp.

An accepted result contains `operationId`, `status: "accepted"` and `record`,
which contains `entity`, `id`, `revision`, `deleted` and normalized `data`.
Changing the payload while reusing an operation ID returns
`409 operation_reused`. JSON object key order does not change operation identity.

A stale base revision returns `status: "conflict"`, `current` and `incoming`.
The operation result durably retains both versions, including incoming note
text. It does not replace the current record or count as an accepted write.
Retrying that operation returns the same conflict snapshot. After resolving a
conflict, submit a new operation ID based on the current server revision.

A tombstone update uses the current server revision and `deleted: true`.
Deleting an unknown record is rejected. Server data, rather than client-supplied
deleted content, becomes the tombstone. A nondeleted write with the current
tombstone revision explicitly restores the record; stale edits cannot silently
resurrect it.

## Pull

`GET /v1/sync/changes?cursor=<opaque-cursor>&limit=100` returns:

```json
{
  "changes": [{
    "sequence": 12,
    "entity": "task",
    "id": "client-generated-record-id",
    "revision": 2,
    "deleted": false,
    "data": {}
  }],
  "nextCursor": "opaque-signed-account-specific-cursor",
  "hasMore": false
}
```

Omit `cursor` for the initial feed. The count limit is 1–200. A page is also
bounded to approximately 2 MiB of stored content, excluding small envelope
overhead. SQL results are streamed without buffering the entire requested page
into PHP memory. Continue while `hasMore` is true; use `nextCursor` even when
there are fewer entries than the requested count.

The cursor is authenticated with an HMAC key derived from the application key
and includes account identity, server recovery epoch and last returned sequence.
It is not an authorization credential. A different account's cursor is rejected;
modifying one is rejected. Empty pages preserve the existing position rather
than advancing to another account's global maximum sequence.

`409 resync_required` means the server recovery epoch changed. Preserve pending
local work and perform controlled reconciliation. The backend exposes this
detection, but a full database backup/restore workflow is a separate operation;
this endpoint does not implement one. No feed/history/idempotency pruning runs
automatically in this increment, so retention must be designed before enabling
pruning or accommodating substantially larger data volumes.

## Completion dates

Servers that accept `completedOn` advertise `supportsCompletionDates: true`
in the content feed. The optional `YYYY-MM-DD` date belongs to a completed
task or to one completed occurrence, with the recurrence's original date still
used for its identity. The date is the device's calendar day of completion.
Reopening removes it. An old client omitting the field on an edit preserves an
existing date. A historical restore can explicitly set null when the selected
version has no date. No date is inferred from the plan or update timestamp.

Clients send the legacy shape to a server without the capability and retain
their dated completions locally. After a server upgrade they reconcile those
dates with the current record before publishing them. The operation wire remains
immutable after it is leased. Upgrade the API before publishing new clients for
cross-device statistics. Keep this capability enabled through server rollback
procedures while clients can still have leased operations containing the field.

## Content rules and relationships

- The main feed advertises `supportsBoardOrder: true` when the server accepts
  `board_order` push operations. Their ID is the day (`YYYY-MM-DD` or
  `unscheduled`) and the payload holds `day` plus a unique, ordered
  `taskKeys` array of task or occurrence IDs. Keys hold display positions and
  do not grant access to the referenced records.
- `GET /v1/sync/board-order` carries these records with the same pagination
  rules and a separate account-scoped cursor. Clients keep order changes
  pending while the server lacks support. An order already on the server takes
  precedence over an old device-only order during first import.

- Tasks: trimmed nonempty title up to 300 characters; `unscheduled`, `day`, or
  `week`; calendar dates validated without normalization of nonexistent dates;
  week dates are Mondays. Time uses `HH:MM` and is available only for day tasks.
  Daily/weekly/monthly/yearly recurrence belongs to day tasks and supports an inclusive end
  date (or no end date). Monthly repeats clamp to the last day of shorter months; yearly February 29 repeats use February 28 in non-leap years. Per-occurrence completion, moves and cancellations require a matching recurrence date.
- An occurrence exception with `cancelled: true` hides that original occurrence even if it was moved. The change feed advertises support with `supportsOccurrenceCancellation: true`. Clients keep cancellations pending until the server advertises support.
- Lists: trimmed nonempty name up to 80 characters, case-insensitive uniqueness
  within the account, and an unsigned 32-bit color value.
- Notes: title up to 300 characters; `deltaJson` holds a text-only Quill Delta
  document up to 256 KiB ending in a newline. Supported formatting is checked
  before persistence. Embedded objects and retain/delete edit operations are
  rejected. Plain text is always derived by the server. Its duplication in the
  record means a stored note can be larger than its Delta document.
- Task list/note references and occurrence parents must exist and be nondeleted
  in the same account. Deleting a list or note unlinks related tasks; every
  affected task gets its own revision and feed/history entry in that transaction.
- Deleting a task tombstones its occurrence exceptions. Changing a task's rule
  tombstones exceptions whose original dates no longer belong to the recurrence.

## Record history and administration

Record writes, change entries, history versions, relationship cleanup and
operation acknowledgements are transactional. Account row locks serialize
concurrent writes that share references or operation IDs.

`RecordService` provides bounded list, get and history operations for the HTTP
layer. History pages contain revision metadata, not every large document.
Restoring a retained nondeleted history version requires its history revision,
the expected current revision and a new stable operation ID. It uses ordinary
validation, reference checks, revision conflicts and the target account's feed.
Restoring a list/note does not automatically reconstruct previously removed
task links. Restore the relevant tasks explicitly if needed.

These services are internal application boundaries. The HTTP layer must enforce
authenticated session scope, full owner policy and auditing before passing an
administrative target. An ordinary actor attempting a cross-account mutation is
also denied by the record service; blocked users cannot use ordinary sync.
