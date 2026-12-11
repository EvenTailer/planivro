<?php
declare(strict_types=1);

test('sync preserves a dated completion across retry and a legacy title edit', function (): void {
    contentUser('alice');
    contentUser('bob');
    [$records, $sync] = contentServices();
    $task = contentTask('shared-id', ['completed' => true, 'completedOn' => '2026-12-14']);
    $finish = contentOp('finish-once', 'task', $task);
    $first = $sync->push('alice', [$finish]);
    expect($first['results'][0]['status'] === 'accepted');
    $retry = $sync->push('alice', [$finish]);
    expect($retry['results'][0]['status'] === 'accepted');
    expect(count($sync->changes('alice', null)['changes']) === 1);
    expect($sync->changes('alice', null)['changes'][0]['data']['completedOn'] === '2026-12-14');
    expect($sync->changes('bob', null)['changes'] === []);

    $legacy = $task;
    unset($legacy['completedOn']);
    $legacy['title'] = 'Renamed on an earlier release';
    $edit = $sync->push('alice', [contentOp('legacy-edit', 'task', $legacy, 1)]);
    expect($edit['results'][0]['status'] === 'accepted');
    $updated = $records->get('alice', 'task', 'shared-id')['data'];
    expect($updated['title'] === $legacy['title']);
    expect($updated['completedOn'] === '2026-12-14');

    $legacy['completed'] = false;
    $sync->push('alice', [contentOp('reopen', 'task', $legacy, 2)]);
    expect(($records->get('alice', 'task', 'shared-id')['data']['completedOn'] ?? null) === null);
    $legacy['completed'] = true;
    $sync->push('alice', [contentOp('legacy-finish', 'task', $legacy, 3)]);
    $recompleted = $records->get('alice', 'task', 'shared-id')['data'];
    expect($recompleted['completed'] === true);
    expect(($recompleted['completedOn'] ?? null) === null, 'Legacy action has no reliable date.');

    $records->restore('alice', 'alice', 'task', 'shared-id', 1, 4, 'restore-dated');
    expect($records->get('alice', 'task', 'shared-id')['data']['completedOn'] === '2026-12-14');
    $records->restore('alice', 'alice', 'task', 'shared-id', 4, 5, 'restore-undated');
    expect(($records->get('alice', 'task', 'shared-id')['data']['completedOn'] ?? null) === null);
});

test('completion dates survive moving one repeat without dating its siblings', function (): void {
    contentUser('alice');
    [$records, $sync] = contentServices();
    $task = contentTask('habit', [
        'schedule' => 'day', 'plannedDate' => '2026-12-11',
        'recurrence' => ['frequency' => 'daily', 'weekdays' => [], 'until' => null],
    ]);
    $sync->push('alice', [contentOp('create-habit', 'task', $task)]);
    $override = [
        'taskId' => 'habit', 'originalDate' => '2026-12-11',
        'completed' => true, 'completedOn' => '2026-12-14', 'hasMoved' => false,
    ];
    $result = $sync->push('alice', [contentOp('finish-repeat', 'occurrence', $override)]);
    expect($result['results'][0]['status'] === 'accepted');
    $legacyMove = $override;
    unset($legacyMove['completedOn']);
    $legacyMove['hasMoved'] = true;
    $legacyMove['movedDate'] = '2026-12-16';
    $sync->push('alice', [contentOp('move-repeat', 'occurrence', $legacyMove, 1)]);
    $moved = $records->get('alice', 'occurrence', 'habit@2026-12-11')['data'];
    expect($moved['movedDate'] === '2026-12-16');
    expect($moved['completedOn'] === '2026-12-14');

    $sibling = array_replace($override, [
        'originalDate' => '2026-12-12', 'completed' => false, 'completedOn' => null,
    ]);
    $sync->push('alice', [contentOp('other-repeat', 'occurrence', $sibling)]);
    expect(($records->get('alice', 'occurrence', 'habit@2026-12-12')['data']['completedOn'] ?? null) === null);
});

test('sync rejects impossible completion dates and date-time values', function (): void {
    contentUser('alice');
    [, $sync] = contentServices();
    foreach (['2026-02-29', '2026-12-14T23:59:00Z'] as $index => $invalid) {
        $task = contentTask('invalid-date', ['completed' => true, 'completedOn' => $invalid]);
        expectError(fn () => $sync->push('alice', [contentOp('invalid-' . $index, 'task', $task)]),
            422, 'invalid_content');
    }
    expect($sync->changes('alice', null)['changes'] === []);
});
