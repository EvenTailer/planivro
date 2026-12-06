<?php
declare(strict_types=1);

use Planivro\Tasks\TaskValidator;

test('subtask contract defaults legacy tasks and validates stable checklist entries', function (): void {
    $validator = new TaskValidator();
    $task = contentTask();
    expect($validator->validate($task, $task['id'])['subtasks'] === []);
    $step = ['id' => 'step-1', 'title' => '  First step  ', 'completed' => true];
    $validated = $validator->validate($task + ['subtasks' => [$step]], $task['id']);
    expect($validated['subtasks'] === [['id' => 'step-1', 'title' => 'First step', 'completed' => true]]);
    foreach ([null, false, ['wrong' => $step], [$step, $step], [['id' => 'bad@id', 'title' => 'A', 'completed' => false]],
        [['id' => 'step', 'title' => '', 'completed' => false]], [['id' => 'step', 'title' => 'A', 'completed' => 1]],
        array_fill(0, 101, $step)] as $invalid) {
        try {
            $validator->validate($task + ['subtasks' => $invalid], $task['id']);
            throw new RuntimeException('Invalid checklist was accepted.');
        } catch (InvalidArgumentException) {
        }
    }
});

test('repeated checklist completion is occurrence scoped and survives stable template rename', function (): void {
    contentUser('alice');
    contentUser('bob');
    [$records, $sync] = contentServices();
    $task = contentTask(changes: ['schedule' => 'day', 'plannedDate' => '2026-12-07',
        'recurrence' => ['frequency' => 'daily', 'weekdays' => [], 'until' => null],
        'subtasks' => [['id' => 'step-1', 'title' => 'Step one', 'completed' => true],
            ['id' => 'step-2', 'title' => 'Step two', 'completed' => false]]]);
    foreach (['alice', 'bob'] as $user) {
        $sync->push($user, [contentOp('create-task', 'task', $task)]);
    }
    expect($records->get('alice', 'task', 'task-1')['data']['subtasks'][0]['completed'] === false);
    $occurrence = ['taskId' => 'task-1', 'originalDate' => '2026-12-07', 'hasMoved' => true,
        'movedDate' => '2026-12-20', 'completed' => false, 'completedSubtaskIds' => ['step-1', 'step-2']];
    foreach (['alice', 'bob'] as $user) {
        $sync->push($user, [contentOp('mark-one', 'occurrence', $occurrence)]);
    }
    $tomorrow = array_replace($occurrence, ['originalDate' => '2026-12-08', 'hasMoved' => false,
        'movedDate' => null, 'completedSubtaskIds' => []]);
    $sync->push('alice', [contentOp('tomorrow', 'occurrence', $tomorrow)]);
    expect($records->get('alice', 'occurrence', 'task-1@2026-12-08')['data']['completedSubtaskIds'] === []);
    $task['subtasks'][0]['title'] = 'Renamed step';
    $sync->push('alice', [contentOp('rename', 'task', $task, 1)]);
    expect($records->get('alice', 'occurrence', 'task-1@2026-12-07')['data']['completedSubtaskIds'] === ['step-1', 'step-2']);
    $task['subtasks'] = [$task['subtasks'][1]];
    $sync->push('alice', [contentOp('remove-step', 'task', $task, 2)]);
    $cleaned = $records->get('alice', 'occurrence', 'task-1@2026-12-07')['data'];
    expect($cleaned['completedSubtaskIds'] === ['step-2']);
    expect($cleaned['movedDate'] === '2026-12-20' && $cleaned['hasMoved'] === true);
    expect($records->get('bob', 'occurrence', 'task-1@2026-12-07')['data']['completedSubtaskIds'] === ['step-1', 'step-2']);
    foreach ([['missing'], ['step-2', 'step-2'], [true], null] as $invalid) {
        $bad = array_replace($tomorrow, ['completedSubtaskIds' => $invalid]);
        expectError(fn () => $sync->push('alice', [contentOp('bad-' . bin2hex(random_bytes(3)), 'occurrence', $bad, 1)]),
            422, 'invalid_content');
    }
});
