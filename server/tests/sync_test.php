<?php
declare(strict_types=1);

use Planivro\Notes\NoteValidator;
use Planivro\Shared\ContentValues;
use Planivro\Shared\Database;
use Planivro\Sync\ContentValidator;
use Planivro\Sync\CursorCodec;
use Planivro\Sync\RecordRepository;
use Planivro\Sync\RecordService;
use Planivro\Sync\RelationshipCleanup;
use Planivro\Sync\SyncService;
use Planivro\Tasks\TaskValidator;

function contentUser(string $id, string $role = 'user', string $status = 'active'): void
{
    db()->run('INSERT INTO users (id,email,password_hash,role,status,email_verified_at,created_at) VALUES (?,?,?,?,?,?,?)',
        [$id, $id . '@example.test', 'not-used-in-content-tests', $role, $status, clock()->now(), clock()->now()]);
}

function contentServices(?Database $database = null): array
{
    $database ??= db();
    $tasks = new TaskValidator();
    $repository = new RecordRepository($database, clock());
    $validator = new ContentValidator($database, $tasks, new NoteValidator());
    $records = new RecordService($database, clock(), $validator, $repository,
        new RelationshipCleanup($database, $repository, $tasks));
    return [$records, new SyncService($database, $records, new CursorCodec(str_repeat('k', 32)))];
}

function contentOp(string $operationId, string $entity, array $data, int $base = 0, bool $deleted = false): array
{
    return [
        'operationId' => $operationId, 'entity' => $entity,
        'id' => $entity === 'occurrence' ? $data['taskId'] . '@' . $data['originalDate'] : $data['id'],
        'baseRevision' => $base, 'deleted' => $deleted, 'data' => $data,
    ];
}

test('board orders have an account-scoped feed and reject invalid or stale writes', function (): void {
    contentUser('alice');
    contentUser('bob');
    [$records, $sync] = contentServices();
    $day = '2026-12-08';
    $keys = ['task-2', 'task-1@2026-12-07'];
    $operation = [
        'operationId' => 'order-1', 'entity' => 'board_order', 'id' => $day,
        'baseRevision' => 0, 'deleted' => false, 'data' => ['day' => $day, 'taskKeys' => $keys],
    ];
    expect($sync->push('alice', [$operation])['results'][0]['status'] === 'accepted');
    expect($records->get('alice', 'board_order', $day)['data']['taskKeys'] === $keys);
    expect($sync->changes('alice', null)['changes'] === []);
    expect($sync->changes('alice', null)['supportsBoardOrder'] === true);
    $order = $sync->changes('alice', null, boardOrder: true);
    expect($order['changes'][0]['data']['taskKeys'] === $keys);
    expect($sync->changes('bob', null, boardOrder: true)['changes'] === []);
    expectError(fn() => $sync->changes('bob', $order['nextCursor'], boardOrder: true), 403, 'cursor_account_mismatch');
    expectError(fn() => $sync->changes('alice', $order['nextCursor']), 403, 'cursor_account_mismatch');
    $duplicate = array_replace($operation, [
        'operationId' => 'order-bad', 'baseRevision' => 1,
        'data' => ['day' => $day, 'taskKeys' => ['task-2', 'task-2']],
    ]);
    expectError(fn() => $sync->push('alice', [$duplicate]), 422, 'invalid_content');
    $stale = array_replace($operation, ['operationId' => 'order-stale']);
    expect($sync->push('alice', [$stale])['results'][0]['status'] === 'conflict');
});

function contentTask(string $id = 'task-1', array $changes = []): array
{
    return array_replace([
        'id' => $id, 'title' => 'A task', 'schedule' => 'unscheduled',
        'plannedDate' => null, 'recurrence' => ['frequency' => 'none', 'weekdays' => [], 'until' => null],
        'completed' => false, 'listId' => null, 'noteId' => null,
        'scheduledTime' => null, 'reminderAt' => null,
    ], $changes);
}

function contentNote(string $id = 'note-1', string $text = 'A note'): array
{
    return ['id' => $id, 'title' => 'Note', 'deltaJson' => json_encode([['insert' => $text . "\n"]], JSON_THROW_ON_ERROR)];
}

test('sync operation retry is canonical, account-scoped and creates one revision', function (): void {
    contentUser('alice');
    contentUser('bob');
    [$records, $sync] = contentServices();
    $operation = contentOp('op-1', 'task', contentTask());
    $first = $sync->push('alice', [$operation]);
    $operation['data'] = array_reverse($operation['data'], true);
    expect(ContentValues::canonical($sync->push('alice', [$operation])) === ContentValues::canonical($first),
        'A retried operation must return the same JSON values, regardless of object key order.');
    expect((int)db()->one('SELECT COUNT(*) AS n FROM changes')['n'] === 1);
    $changed = $operation;
    $changed['data']['title'] = 'A different operation';
    expectError(fn() => $sync->push('alice', [$changed]), 409, 'operation_reused');
    $sync->push('bob', [$operation]);
    expect($records->get('alice', 'task', 'task-1')['revision'] === 1);
    expect($records->get('bob', 'task', 'task-1')['revision'] === 1);
    expect(count($sync->changes('alice', null)['changes']) === 1);
});

test('content references cannot cross accounts and blocked users cannot sync', function (): void {
    contentUser('alice');
    contentUser('bob');
    [$records, $sync] = contentServices();
    $sync->push('bob', [contentOp('list-bob', 'list', ['id' => 'private-list', 'name' => 'Private', 'color' => 1])]);
    expectError(fn() => $sync->push('alice', [contentOp('task-alice', 'task', contentTask(changes: ['listId' => 'private-list']))]),
        422, 'invalid_content');
    expectError(fn() => $records->apply('alice', 'bob', contentOp('forbidden', 'task', contentTask())), 403, 'owner_required');
    expect((int)db()->one("SELECT COUNT(*) AS n FROM records WHERE user_id='alice'")['n'] === 0);
    db()->run("UPDATE users SET status='blocked' WHERE id='alice'");
    expectError(fn() => $sync->changes('alice', null), 403, 'account_blocked');
    expectError(fn() => $sync->push('alice', [contentOp('blocked', 'task', contentTask())]), 403, 'account_blocked');
});

test('conflicting note versions remain durable without replacing current text', function (): void {
    contentUser('alice');
    [$records, $sync] = contentServices();
    $sync->push('alice', [contentOp('note-new', 'note', contentNote(text: 'Original'))]);
    $sync->push('alice', [contentOp('note-online', 'note', contentNote(text: 'Online'), 1)]);
    $offline = contentOp('note-offline', 'note', contentNote(text: 'Offline'), 1);
    $conflict = $sync->push('alice', [$offline])['results'][0];
    expect($conflict['status'] === 'conflict');
    expect($conflict['current']['data']['plainText'] === "Online\n");
    expect(str_contains($conflict['incoming']['data']['deltaJson'], 'Offline'));
    expect(ContentValues::canonical($sync->push('alice', [$offline])['results'][0]) === ContentValues::canonical($conflict),
        'A retried conflict must preserve both original JSON versions.');
    expect($records->get('alice', 'note', 'note-1')['revision'] === 2);
    $durable = json_decode(db()->one("SELECT result FROM operations WHERE operation_id='note-offline'")['result'], true);
    expect(ContentValues::canonical($durable) === ContentValues::canonical($conflict),
        'The durable conflict result must preserve every incoming and current value.');
    expect((int)db()->one('SELECT COUNT(*) AS n FROM changes')['n'] === 2);
});

test('deleting a list atomically unlinks tasks and emits revisions for both', function (): void {
    contentUser('alice');
    [$records, $sync] = contentServices();
    $list = ['id' => 'list-1', 'name' => 'Work', 'color' => 4283595109];
    $sync->push('alice', [contentOp('list-new', 'list', $list),
        contentOp('task-new', 'task', contentTask(changes: ['listId' => 'list-1']))]);
    $sync->push('alice', [contentOp('list-delete', 'list', $list, 1, true)]);
    expect($records->get('alice', 'list', 'list-1')['deleted']);
    expect($records->get('alice', 'task', 'task-1')['data']['listId'] === null);
    expect($records->get('alice', 'task', 'task-1')['revision'] === 2);
    expect((int)db()->one('SELECT COUNT(*) AS n FROM changes')['n'] === 4);
    expect((int)db()->one('SELECT COUNT(*) AS n FROM record_history')['n'] === 4);
    $records->restore('alice', 'alice', 'list', 'list-1', 1, 2, 'list-restore');
    expect(!$records->get('alice', 'list', 'list-1')['deleted']);
    expect($records->get('alice', 'task', 'task-1')['data']['listId'] === null);
});

test('deleting an identifier named null does not unlink JSON-null references or loop across chunks', function (): void {
    contentUser('alice');
    [$records, $sync] = contentServices();
    $list = ['id' => 'null', 'name' => 'A valid identifier', 'color' => 1];
    $sync->push('alice', [contentOp('null-list', 'list', $list)]);
    $unlinked = [];
    for ($index = 0; $index < 100; $index++) {
        $unlinked[] = contentOp('unlinked-' . $index, 'task', contentTask('unlinked-' . $index));
    }
    $sync->push('alice', $unlinked);
    $sync->push('alice', [contentOp('linked', 'task', contentTask('linked', ['listId' => 'null']))]);
    // This guard makes an accidental unbounded repeat fail immediately, while
    // also proving that tasks whose old reference is JSON null are never touched.
    db()->run("CREATE TRIGGER reject_unrelated_unlink BEFORE UPDATE ON records FOR EACH ROW
        BEGIN IF OLD.kind='task' AND JSON_TYPE(JSON_EXTRACT(OLD.payload,'$.listId'))='NULL'
        THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='unrelated task was touched'; END IF; END");
    try {
        $sync->push('alice', [contentOp('delete-null-list', 'list', $list, 1, true)]);
    } finally {
        db()->run('DROP TRIGGER reject_unrelated_unlink');
    }
    expect($records->get('alice', 'task', 'linked')['data']['listId'] === null);
    expect((int)db()->one("SELECT COUNT(*) AS n FROM records WHERE kind='task' AND revision=1")['n'] === 100);
    expect((int)db()->one('SELECT COUNT(*) AS n FROM changes')['n'] === 104);
});

test('failed change insertion rolls back content, history, cascade and operation acknowledgement', function (): void {
    contentUser('alice');
    [$records, $sync] = contentServices();
    $list = ['id' => 'list-1', 'name' => 'Work', 'color' => 1];
    $sync->push('alice', [contentOp('list-new', 'list', $list),
        contentOp('task-new', 'task', contentTask(changes: ['listId' => 'list-1']))]);
    db()->run("CREATE TRIGGER reject_content_change BEFORE INSERT ON changes FOR EACH ROW
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='injected write failure'");
    try {
        $failed = false;
        try {
            $sync->push('alice', [contentOp('list-delete', 'list', $list, 1, true)]);
        } catch (PDOException) {
            $failed = true;
        }
        expect($failed);
        expect(!$records->get('alice', 'list', 'list-1')['deleted']);
        expect($records->get('alice', 'task', 'task-1')['data']['listId'] === 'list-1');
        expect((int)db()->one('SELECT COUNT(*) AS n FROM changes')['n'] === 2);
        expect((int)db()->one('SELECT COUNT(*) AS n FROM record_history')['n'] === 2);
        expect(db()->one("SELECT * FROM operations WHERE operation_id='list-delete'") === null);
    } finally {
        db()->run('DROP TRIGGER reject_content_change');
    }
    $sync->push('alice', [contentOp('list-delete', 'list', $list, 1, true)]);
    expect($records->get('alice', 'list', 'list-1')['deleted']);
});

test('cursor pagination cannot cross accounts, skip later writes or survive a restore epoch', function (): void {
    contentUser('alice');
    contentUser('bob');
    [, $sync] = contentServices();
    $sync->push('alice', [contentOp('a1', 'task', contentTask('a1')), contentOp('a2', 'task', contentTask('a2'))]);
    $sync->push('bob', [contentOp('b1', 'task', contentTask('b1'))]);
    $first = $sync->changes('alice', null, 1);
    expect($first['hasMore'] && count($first['changes']) === 1);
    $second = $sync->changes('alice', $first['nextCursor'], 1);
    expect(!$second['hasMore'] && $second['changes'][0]['id'] === 'a2');
    $empty = $sync->changes('alice', $second['nextCursor']);
    expect($empty['changes'] === [] && $empty['nextCursor'] === $second['nextCursor']);
    expectError(fn() => $sync->changes('bob', $first['nextCursor']), 403, 'cursor_account_mismatch');
    expectError(fn() => $sync->changes('alice', $first['nextCursor'] . 'x'), 422, 'invalid_cursor');
    $sync->push('alice', [contentOp('a3', 'task', contentTask('a3'))]);
    expect($sync->changes('alice', $empty['nextCursor'])['changes'][0]['id'] === 'a3');
    db()->run("UPDATE settings SET value='restored-epoch' WHERE name='sync_epoch'");
    expectError(fn() => $sync->changes('alice', $second['nextCursor']), 409, 'resync_required');
});

test('occurrences validate their own parent and become tombstones after a rule change', function (): void {
    contentUser('alice');
    [$records, $sync] = contentServices();
    $task = contentTask(changes: ['schedule' => 'day', 'plannedDate' => '2026-12-07',
        'recurrence' => ['frequency' => 'weekly', 'weekdays' => [1], 'until' => '2026-12-31']]);
    $sync->push('alice', [contentOp('task-new', 'task', $task)]);
    $occurrence = ['taskId' => 'task-1', 'originalDate' => '2026-12-07', 'hasMoved' => true,
        'movedDate' => '2026-12-08', 'completed' => true];
    $sync->push('alice', [contentOp('occurrence-new', 'occurrence', $occurrence)]);
    $cancelled = $occurrence + ['cancelled' => true];
    $sync->push('alice', [contentOp('occurrence-cancel', 'occurrence', $cancelled, 1)]);
    $sync->push('alice', [contentOp('occurrence-old-client', 'occurrence', $occurrence, 2)]);
    expect($records->get('alice', 'occurrence', 'task-1@2026-12-07')['data']['cancelled'] === true);
    expect($sync->changes('alice', null)['supportsOccurrenceCancellation'] === true);
    $invalid = $occurrence;
    $invalid['originalDate'] = '2026-12-08';
    expectError(fn() => $sync->push('alice', [contentOp('occurrence-invalid', 'occurrence', $invalid)]), 422, 'invalid_content');
    $task['recurrence']['weekdays'] = [2];
    $sync->push('alice', [contentOp('task-rule', 'task', $task, 1)]);
    expect($records->get('alice', 'occurrence', 'task-1@2026-12-07')['deleted']);
});

test('owner changes and restores target content without copying it into the owner account', function (): void {
    contentUser('owner', 'owner');
    contentUser('alice', status: 'blocked');
    [$records, $sync] = contentServices();
    $records->apply('owner', 'alice', contentOp('owner-create', 'note', contentNote(text: 'First')));
    $records->apply('owner', 'alice', contentOp('owner-update', 'note', contentNote(text: 'Second'), 1));
    $restored = $records->restore('owner', 'alice', 'note', 'note-1', 1, 2, 'owner-restore');
    expect($restored['record']['revision'] === 3 && $restored['record']['data']['plainText'] === "First\n");
    expect($sync->changes('owner', null)['changes'] === []);
    expect((int)db()->one("SELECT COUNT(*) AS n FROM changes WHERE user_id='alice'")['n'] === 3);
    $stale = $records->restore('owner', 'alice', 'note', 'note-1', 1, 1, 'owner-stale');
    expect($stale['status'] === 'conflict' && $stale['current']['revision'] === 3);
});

test('invalid rich text cannot replace an existing note', function (): void {
    contentUser('alice');
    [$records, $sync] = contentServices();
    $sync->push('alice', [contentOp('note-new', 'note', contentNote())]);
    foreach ([
        [['insert' => []], ['insert' => "\n"]],
        [['insert' => 'Text', 'attributes' => ['color' => 'not-a-color']], ['insert' => "\n"]],
        [['insert' => 'Text', 'attributes' => ['size' => 1e100]], ['insert' => "\n"]],
        [['retain' => 10]],
    ] as $index => $delta) {
        $note = contentNote();
        $note['deltaJson'] = json_encode($delta, JSON_THROW_ON_ERROR);
        expectError(fn() => $sync->push('alice', [contentOp('bad-note-' . $index, 'note', $note, 1)]), 422, 'invalid_content');
    }
    expect($records->get('alice', 'note', 'note-1')['data']['plainText'] === "A note\n");
    expect((int)db()->one('SELECT COUNT(*) AS n FROM operations')['n'] === 1);
});

test('empty Delta formatting objects round-trip without becoming attribute arrays', function (): void {
    contentUser('alice');
    [$records, $sync] = contentServices();
    $note = contentNote();
    $note['deltaJson'] = '[{"insert":"Readable\\n","attributes":{}}]';
    $sync->push('alice', [contentOp('empty-attributes', 'note', $note)]);
    $document = json_decode($records->get('alice', 'note', 'note-1')['data']['deltaJson']);
    expect(!isset($document[0]->attributes), 'An empty formatting object is removed, not encoded as a JSON array.');
    expect($document[0]->insert === "Readable\n");
    $note['deltaJson'] = '[{"insert":"Invalid\\n","attributes":[]}]';
    expectError(fn() => $sync->push('alice', [contentOp('array-attributes', 'note', $note, 1)]), 422, 'invalid_content');
});

test('owner writes use current locking reads after an earlier repeatable-read snapshot', function (): void {
    contentUser('owner', 'owner');
    contentUser('alice');
    [$records, $sync] = contentServices();
    $sync->push('alice', [contentOp('initial', 'task', contentTask())]);
    $other = new Database(new PDO(getenv('PLANIVRO_TEST_DB_DSN'), getenv('PLANIVRO_TEST_DB_USER') ?: 'root',
        getenv('PLANIVRO_TEST_DB_PASSWORD') ?: ''));
    [, $otherSync] = contentServices($other);
    db()->transaction(function () use ($records, $otherSync): void {
        db()->one('SELECT id FROM users WHERE id=?', ['owner']);
        $newer = contentOp('newer', 'task', contentTask(changes: ['title' => 'Newer']), 1);
        $otherSync->push('alice', [$newer, contentOp('new-list', 'list', ['id' => 'later-list', 'name' => 'Later', 'color' => 1])]);
        $stale = $records->apply('owner', 'alice', contentOp('owner-stale', 'task', contentTask(changes: ['title' => 'Old']), 1));
        expect($stale['status'] === 'conflict' && $stale['current']['revision'] === 2,
            'A prior transaction snapshot cannot replace current revision checks.');
        $retry = $records->apply('owner', 'alice', $newer);
        expect($retry['status'] === 'accepted' && $retry['record']['revision'] === 2,
            'Idempotency lookup must see operations committed after the earlier snapshot.');
        $created = $records->apply('owner', 'alice', contentOp('owner-new', 'task', contentTask('later-task', ['listId' => 'later-list'])));
        expect($created['status'] === 'accepted', 'Reference validation must see the current committed related record.');
    });
    expect($records->get('alice', 'task', 'task-1')['data']['title'] === 'Newer');
});

test('invalid task dates and privilege-bearing operation fields are rejected', function (): void {
    contentUser('alice');
    [, $sync] = contentServices();
    foreach ([
        ['title' => str_repeat('x', 301)],
        ['schedule' => 'day', 'plannedDate' => '2026-02-30'],
        ['schedule' => 'week', 'plannedDate' => '2026-12-08'],
        ['schedule' => 'day', 'plannedDate' => '2026-12-07', 'scheduledTime' => '24:00'],
    ] as $index => $changes) {
        expectError(fn() => $sync->push('alice', [contentOp('bad-task-' . $index, 'task', contentTask(changes: $changes))]),
            422, 'invalid_content');
    }
    $operation = contentOp('injection', 'task', contentTask());
    $operation['userId'] = 'other-user';
    expectError(fn() => $sync->push('alice', [$operation]), 422, 'invalid_operation');
    expect((int)db()->one('SELECT COUNT(*) AS n FROM records')['n'] === 0);
});

test('content pages enforce a byte bound as well as a record count', function (): void {
    contentUser('alice');
    [$records, $sync] = contentServices();
    for ($index = 0; $index < 6; $index++) {
        $sync->push('alice', [contentOp('large-' . $index, 'note', contentNote('large-' . $index, str_repeat('x', 240000)))]);
    }
    $page = $records->list('alice', 'note', 100);
    expect($page['hasMore'] && count($page['records']) < 6);
    expect(strlen(ContentValues::canonical($page['records'])) < 2100000);
    $feed = $sync->changes('alice', null, 200);
    expect($feed['hasMore'] && count($feed['changes']) < 6);
    $next = $sync->changes('alice', $feed['nextCursor'], 200);
    expect(count($feed['changes']) + count($next['changes']) === 6);
});
