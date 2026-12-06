<?php
declare(strict_types=1);

use Planivro\Tasks\TaskValidator;

test('task priority defaults legacy payloads and preserves every supported level', function (): void {
    $validator = new TaskValidator();
    $task = [
        'id' => 'priority-task', 'title' => 'Task', 'schedule' => 'unscheduled',
        'recurrence' => ['frequency' => 'none', 'weekdays' => []], 'completed' => false,
    ];
    expect($validator->validate($task, $task['id'])['priority'] === 'none');
    foreach (['none', 'low', 'medium', 'high'] as $priority) {
        expect($validator->validate($task + ['priority' => $priority], $task['id'])['priority'] === $priority);
    }
});

test('task priority rejects unsupported values and types', function (): void {
    $validator = new TaskValidator();
    $task = [
        'id' => 'priority-task', 'title' => 'Task', 'schedule' => 'unscheduled',
        'recurrence' => ['frequency' => 'none', 'weekdays' => []], 'completed' => false,
    ];
    foreach (['urgent', 3, false, [], null] as $invalid) {
        try {
            $validator->validate($task + ['priority' => $invalid], $task['id']);
            throw new RuntimeException('Invalid priority was accepted.');
        } catch (InvalidArgumentException $error) {
            expect($error->getMessage() === 'Invalid task priority.');
        }
    }
});
