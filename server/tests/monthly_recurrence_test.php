<?php
declare(strict_types=1);

use Planivro\Tasks\TaskValidator;

test('monthly and yearly recurrence validation agrees with calendar boundaries', function (): void {
    $validator = new TaskValidator();
    $task = ['id' => 'calendar-task', 'title' => 'Calendar', 'schedule' => 'day',
        'plannedDate' => '2024-01-31', 'completed' => false,
        'recurrence' => ['frequency' => 'monthly', 'weekdays' => [], 'until' => null]];
    $monthly = $validator->validate($task, 'calendar-task');
    expect($validator->isRecurrenceDate($monthly, '2024-02-29'));
    expect(!$validator->isRecurrenceDate($monthly, '2024-02-28'));
    expect($validator->isRecurrenceDate($monthly, '2024-03-31'));
    expect(!$validator->isRecurrenceDate($monthly, '2024-03-29'));
    expect(!$validator->isRecurrenceDate($monthly, '2023-12-31'));
    $task['plannedDate'] = '2024-02-29';
    $task['recurrence'] = ['frequency' => 'yearly', 'weekdays' => [], 'until' => '2028-02-29'];
    $yearly = $validator->validate($task, 'calendar-task');
    expect($validator->isRecurrenceDate($yearly, '2025-02-28'));
    expect(!$validator->isRecurrenceDate($yearly, '2025-03-28'));
    expect($validator->isRecurrenceDate($yearly, '2028-02-29'));
    expect(!$validator->isRecurrenceDate($yearly, '2029-02-28'));
});
