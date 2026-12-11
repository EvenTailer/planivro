<?php
declare(strict_types=1);

namespace Planivro\Tasks;

use DateTimeImmutable;
use Planivro\Shared\ContentValues as Values;

final class TaskValidator
{
    public function validate(array $data, string $id): array
    {
        Values::fields($data, [
            'id', 'title', 'listId', 'schedule', 'plannedDate', 'recurrence',
            'completed', 'completedOn', 'priority', 'noteId', 'scheduledTime', 'reminderAt', 'updatedAt', 'subtasks',
        ], ['id', 'title', 'schedule', 'recurrence', 'completed']);
        if (($data['id'] ?? null) !== $id || !is_bool($data['completed'])) {
            Values::invalid('Invalid task identity or completion state.');
        }
        $schedule = $data['schedule'];
        $priority = array_key_exists('priority', $data) ? $data['priority'] : 'none';
        if (!in_array($priority, ['none', 'low', 'medium', 'high'], true)) {
            Values::invalid('Invalid task priority.');
        }
        if (!in_array($schedule, ['unscheduled', 'day', 'week'], true)) {
            Values::invalid('Invalid task schedule.');
        }
        $date = Values::date($data['plannedDate'] ?? null);
        if (($schedule === 'unscheduled') !== ($date === null)) {
            Values::invalid('A scheduled task needs a date; an unscheduled task must not have one.');
        }
        if ($schedule === 'week' && (new DateTimeImmutable($date))->format('N') !== '1') {
            Values::invalid('Week tasks must use the Monday date.');
        }
        $rule = $this->recurrence($data['recurrence'], $schedule, $date);
        $completedOn = Values::date($data['completedOn'] ?? null);
        if ($completedOn !== null && (!$data['completed'] || $rule['frequency'] !== 'none')) {
            Values::invalid('Only a completed one-time task can have a completion date.');
        }
        $time = $data['scheduledTime'] ?? null;
        if ($time !== null && (!is_string($time) || !preg_match('/^(?:[01][0-9]|2[0-3]):[0-5][0-9]$/D', $time))) {
            Values::invalid('Invalid scheduled time.');
        }
        $reminder = Values::instant($data['reminderAt'] ?? null);
        Values::instant($data['updatedAt'] ?? null);
        if (($schedule !== 'day' && ($time !== null || $reminder !== null))
            || ($rule['frequency'] !== 'none' && $reminder !== null)) {
            Values::invalid('Time or reminder is unsupported for this schedule.');
        }
        foreach (['listId', 'noteId'] as $reference) {
            if (($data[$reference] ?? null) !== null) {
                Values::id($data[$reference]);
            }
        }
        return [
            'id' => $id, 'title' => Values::text($data['title'], 300),
            'listId' => $data['listId'] ?? null, 'schedule' => $schedule,
            'plannedDate' => $date, 'recurrence' => $rule,
            'completed' => $rule['frequency'] === 'none' ? $data['completed'] : false,
            'completedOn' => $completedOn,
            'priority' => $priority,
            'noteId' => $data['noteId'] ?? null, 'scheduledTime' => $time,
            'reminderAt' => $reminder, 'updatedAt' => $data['updatedAt'] ?? null,
            'subtasks' => $this->subtasks(array_key_exists('subtasks', $data) ? $data['subtasks'] : [],
                $rule['frequency'] !== 'none'),
        ];
    }

    private function subtasks(mixed $values, bool $repeats): array
    {
        if (!is_array($values) || !array_is_list($values) || count($values) > 100) {
            Values::invalid('A task supports up to 100 subtasks.');
        }
        $result = [];
        $ids = [];
        foreach ($values as $value) {
            if (!is_array($value)) {
                Values::invalid('Invalid subtask.');
            }
            Values::fields($value, ['id', 'title', 'completed'], ['id', 'title', 'completed']);
            $id = Values::id($value['id']);
            if (isset($ids[$id]) || !is_bool($value['completed'])) {
                Values::invalid('Invalid or duplicate subtask identity or completion.');
            }
            $ids[$id] = true;
            $result[] = ['id' => $id, 'title' => Values::text($value['title'], 300),
                'completed' => $repeats ? false : $value['completed']];
        }
        return $result;
    }

    public function isRecurrenceDate(array $task, string $date): bool
    {
        if ($task['recurrence']['frequency'] === 'none' || $task['schedule'] !== 'day'
            || $date < $task['plannedDate']
            || ($task['recurrence']['until'] !== null && $date > $task['recurrence']['until'])) {
            return false;
        }
        if ($task['recurrence']['frequency'] === 'daily') {
            return true;
        }
        if (in_array($task['recurrence']['frequency'], ['monthly', 'yearly'], true)) {
            $first = new DateTimeImmutable($task['plannedDate']);
            $day = new DateTimeImmutable($date);
            if ($task['recurrence']['frequency'] === 'yearly' && $day->format('m') !== $first->format('m')) {
                return false;
            }
            return (int)$day->format('d') === min((int)$first->format('d'), (int)$day->format('t'));
        }
        $weekdays = $task['recurrence']['weekdays'];
        if ($weekdays === []) {
            $weekdays = [(int)(new DateTimeImmutable($task['plannedDate']))->format('N')];
        }
        return in_array((int)(new DateTimeImmutable($date))->format('N'), $weekdays, true);
    }

    private function recurrence(mixed $rule, string $schedule, ?string $date): array
    {
        if (!is_array($rule)) {
            Values::invalid('Invalid recurrence rule.');
        }
        Values::fields($rule, ['frequency', 'weekdays', 'until'], ['frequency', 'weekdays']);
        $frequency = $rule['frequency'];
        $days = $rule['weekdays'];
        if (!in_array($frequency, ['none', 'daily', 'weekly', 'monthly', 'yearly'], true) || !is_array($days)
            || !array_is_list($days) || count($days) > 7) {
            Values::invalid('Invalid recurrence rule.');
        }
        foreach ($days as $day) {
            if (!is_int($day) || $day < 1 || $day > 7) {
                Values::invalid('Invalid recurrence weekday.');
            }
        }
        $days = array_values(array_unique($days));
        sort($days);
        $until = Values::date($rule['until'] ?? null);
        if ($frequency !== 'none' && ($schedule !== 'day' || ($until !== null && $until < $date))) {
            Values::invalid('Invalid recurrence schedule or end date.');
        }
        return ['frequency' => $frequency, 'weekdays' => $days, 'until' => $until];
    }
}
