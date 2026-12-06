<?php
declare(strict_types=1);

namespace Planivro\Sync;

use Planivro\Shared\Database;
use Planivro\Tasks\TaskValidator;

final class RelationshipCleanup
{
    public function __construct(
        private readonly Database $database,
        private readonly RecordRepository $records,
        private readonly TaskValidator $tasks,
    ) {}

    public function afterWrite(string $actorId, string $userId, string $kind, string $id,
        bool $deleted, array $data): void
    {
        if ($deleted && in_array($kind, ['list', 'note'], true)) {
            $field = $kind === 'list' ? 'listId' : 'noteId';
            do {
                $affected = $this->database->all(
                    "SELECT * FROM records WHERE user_id = ? AND kind = 'task' AND deleted = 0
                     AND JSON_TYPE(JSON_EXTRACT(payload, ?)) = 'STRING'
                     AND JSON_UNQUOTE(JSON_EXTRACT(payload, ?)) = ? ORDER BY id LIMIT 100 FOR UPDATE",
                    [$userId, '$.' . $field, '$.' . $field, $id],
                );
                foreach ($affected as $row) {
                    $task = RecordRepository::decode($row);
                    $task['data'][$field] = null;
                    $this->records->save($actorId, $userId, 'task', $task['id'],
                        $task['revision'] + 1, false, $task['data']);
                }
            } while (count($affected) === 100);
        }
        if ($kind !== 'task') {
            return;
        }
        $after = '';
        do {
            $affected = $this->database->all(
                "SELECT * FROM records WHERE user_id = ? AND kind = 'occurrence' AND deleted = 0 AND id > ?
                 AND JSON_UNQUOTE(JSON_EXTRACT(payload, '$.taskId')) = ? ORDER BY id LIMIT 100 FOR UPDATE",
                [$userId, $after, $id],
            );
            foreach ($affected as $row) {
                $occurrence = RecordRepository::decode($row);
                $after = $occurrence['id'];
                if ($deleted || !$this->tasks->isRecurrenceDate($data, $occurrence['data']['originalDate'])) {
                    $this->records->save($actorId, $userId, 'occurrence', $occurrence['id'],
                        $occurrence['revision'] + 1, true, $occurrence['data']);
                } else {
                    $completed = $occurrence['data']['completedSubtaskIds'] ?? [];
                    $retained = array_values(array_intersect($completed, array_column($data['subtasks'] ?? [], 'id')));
                    if ($retained !== $completed) {
                        $occurrence['data']['completedSubtaskIds'] = $retained;
                        $this->records->save($actorId, $userId, 'occurrence', $occurrence['id'],
                            $occurrence['revision'] + 1, false, $occurrence['data']);
                    }
                }
            }
        } while (count($affected) === 100);
    }
}
