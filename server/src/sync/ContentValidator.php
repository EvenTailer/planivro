<?php
declare(strict_types=1);

namespace Planivro\Sync;

use InvalidArgumentException;
use Planivro\Notes\NoteValidator;
use Planivro\Shared\ApiError;
use Planivro\Shared\ContentValues as Values;
use Planivro\Shared\Database;
use Planivro\Tasks\TaskValidator;

final class ContentValidator
{
    public function __construct(
        private readonly Database $database,
        private readonly TaskValidator $tasks,
        private readonly NoteValidator $notes,
    ) {}

    public function validate(string $userId, string $kind, string $id, array $data): array
    {
        try {
            Values::id($id, $kind === 'occurrence');
            $validated = match ($kind) {
                'task' => $this->task($userId, $id, $data),
                'note' => $this->notes->validate($data, $id),
                'list' => $this->taskList($userId, $id, $data),
                'occurrence' => $this->occurrence($userId, $id, $data),
                'board_order' => $this->boardOrder($id, $data),
                default => Values::invalid('Unsupported content type.'),
            };
            return $validated;
        } catch (InvalidArgumentException $error) {
            throw new ApiError(422, 'invalid_content', $error->getMessage());
        }
    }

    private function task(string $userId, string $id, array $data): array
    {
        $task = $this->tasks->validate($data, $id);
        foreach (['listId' => 'list', 'noteId' => 'note'] as $field => $kind) {
            if ($task[$field] !== null) {
                $this->reference($userId, $kind, $task[$field]);
            }
        }
        return $task;
    }

    private function taskList(string $userId, string $id, array $data): array
    {
        Values::fields($data, ['id', 'name', 'color'], ['id', 'name', 'color']);
        if ($data['id'] !== $id || !is_int($data['color']) || $data['color'] < 0 || $data['color'] > 4294967295) {
            Values::invalid('Invalid list identity or color.');
        }
        $name = Values::text($data['name'], 80);
        $others = $this->database->all(
            "SELECT id, payload FROM records WHERE user_id = ? AND kind = 'list' AND deleted = 0 AND id <> ? FOR UPDATE",
            [$userId, $id],
        );
        foreach ($others as $other) {
            $existing = json_decode($other['payload'], true, 64, JSON_THROW_ON_ERROR);
            if (mb_strtolower($existing['name']) === mb_strtolower($name)) {
                Values::invalid('A list with this name already exists.');
            }
        }
        return ['id' => $id, 'name' => $name, 'color' => $data['color']];
    }

    private function occurrence(string $userId, string $id, array $data): array
    {
        Values::fields($data, ['taskId', 'originalDate', 'completed', 'completedOn', 'movedDate', 'hasMoved', 'completedSubtaskIds', 'cancelled'],
            ['taskId', 'originalDate', 'hasMoved']);
        $taskId = Values::id($data['taskId']);
        $date = Values::date($data['originalDate']);
        $moved = Values::date($data['movedDate'] ?? null);
        $cancelled = array_key_exists('cancelled', $data) ? $data['cancelled'] : false;
        $completedOn = Values::date($data['completedOn'] ?? null);
        if ($date === null || $id !== $taskId . '@' . $date || !is_bool($data['hasMoved'])
            || ($data['hasMoved'] && $moved === null)
            || (!$data['hasMoved'] && $moved !== null)
            || !is_bool($cancelled)
            || (($data['completed'] ?? null) !== null && !is_bool($data['completed']))) {
            Values::invalid('Invalid occurrence identity or exception.');
        }
        if ($completedOn !== null && (($data['completed'] ?? null) !== true || $cancelled)) {
            Values::invalid('Only a completed occurrence can have a completion date.');
        }
        $task = $this->reference($userId, 'task', $taskId);
        if (!$this->tasks->isRecurrenceDate($task, $date)) {
            Values::invalid('This date does not belong to the recurrence rule.');
        }
        $completedSubtasks = array_key_exists('completedSubtaskIds', $data) ? $data['completedSubtaskIds'] : [];
        if (!is_array($completedSubtasks) || !array_is_list($completedSubtasks)
            || count($completedSubtasks) > 100 || count(array_unique($completedSubtasks, SORT_REGULAR)) !== count($completedSubtasks)) {
            Values::invalid('Invalid subtask completion list.');
        }
        $subtaskIds = array_column($task['subtasks'] ?? [], 'id');
        foreach ($completedSubtasks as $subtaskId) {
            Values::id($subtaskId);
            if (!in_array($subtaskId, $subtaskIds, true)) {
                Values::invalid('A completed subtask does not belong to this task.');
            }
        }
        sort($completedSubtasks);
        $exception = [
            'taskId' => $taskId, 'originalDate' => $date, 'completed' => $data['completed'] ?? null,
            'completedOn' => $completedOn,
            'movedDate' => $moved, 'hasMoved' => $data['hasMoved'],
            'completedSubtaskIds' => $completedSubtasks,
        ];
        if ($cancelled) {
            $exception['cancelled'] = true;
        }
        return $exception;
    }

    private function boardOrder(string $id, array $data): array
    {
        Values::fields($data, ['day', 'taskKeys'], ['day', 'taskKeys']);
        $keys = $data['taskKeys'];
        if ($data['day'] !== $id || !is_array($keys) || !array_is_list($keys)) {
            Values::invalid('Invalid board order.');
        }
        if ($id !== 'unscheduled') {
            Values::date($id);
        }
        $seen = [];
        foreach ($keys as $key) {
            $occurrence = is_string($key) && str_contains($key, '@');
            Values::id($key, $occurrence);
            if ($occurrence) {
                Values::date(explode('@', $key, 2)[1]);
            }
            if (isset($seen[$key])) {
                Values::invalid('Duplicate board order entry.');
            }
            $seen[$key] = true;
        }
        return ['day' => $id, 'taskKeys' => $keys];
    }

    private function reference(string $userId, string $kind, string $id): array
    {
        $record = $this->database->one(
            'SELECT payload FROM records WHERE user_id = ? AND kind = ? AND id = ? AND deleted = 0 FOR UPDATE',
            [$userId, $kind, $id],
        );
        if ($record === null) {
            Values::invalid('A related record does not exist in this account.');
        }
        return json_decode($record['payload'], true, 64, JSON_THROW_ON_ERROR);
    }
}
