<?php
declare(strict_types=1);

namespace Planivro\Sync;

use InvalidArgumentException;
use Planivro\Shared\ApiError;
use Planivro\Shared\Clock;
use Planivro\Shared\ContentValues as Values;
use Planivro\Shared\Database;

final class RecordService
{
    public function __construct(
        private readonly Database $database,
        private readonly Clock $clock,
        private readonly ContentValidator $validator,
        private readonly RecordRepository $records,
        private readonly RelationshipCleanup $relationships,
    ) {}

    public function get(string $userId, string $kind, string $id): array
    {
        $this->identity($kind, $id);
        return $this->records->find($userId, $kind, $id)
            ?? throw new ApiError(404, 'record_not_found', 'Record not found.');
    }

    public function list(string $userId, string $kind, int $limit = 100, int $offset = 0): array
    {
        $this->identity($kind);
        $this->pagination($limit, $offset);
        $page = ContentPage::read($this->database,
            'SELECT * FROM records WHERE user_id = ? AND kind = ? ORDER BY id LIMIT ' . ($limit + 1) . ' OFFSET ' . $offset,
            [$userId, $kind], $limit,
        );
        $items = array_map(RecordRepository::decode(...), $page['rows']);
        return ['records' => $items, 'nextOffset' => $offset + count($items), 'hasMore' => $page['hasMore']];
    }

    public function history(string $userId, string $kind, string $id, int $limit = 100, int $offset = 0): array
    {
        $this->identity($kind, $id);
        $this->pagination($limit, $offset);
        $rows = $this->database->all(
            'SELECT revision,deleted,actor_id,created_at FROM record_history WHERE user_id=? AND kind=? AND id=?
             ORDER BY revision DESC LIMIT ' . ($limit + 1) . ' OFFSET ' . $offset,
            [$userId, $kind, $id],
        );
        $hasMore = count($rows) > $limit;
        $rows = array_slice($rows, 0, $limit);
        $history = array_map(static fn(array $row): array => [
            'revision' => (int)$row['revision'], 'deleted' => (bool)$row['deleted'],
            'actorId' => $row['actor_id'], 'createdAt' => (int)$row['created_at'],
        ], $rows);
        return ['history' => $history, 'nextOffset' => $offset + count($rows), 'hasMore' => $hasMore];
    }

    public function apply(string $actorId, string $userId, array $operation): array
    {
        $operation = Operation::parse($operation);
        $hash = hash('sha256', Values::canonical($operation));
        return $this->database->transaction(function () use ($actorId, $userId, $operation, $hash): array {
            $this->lockWriter($actorId, $userId);
            $saved = $this->database->one('SELECT request_hash,result FROM operations WHERE user_id=? AND operation_id=? FOR UPDATE',
                [$userId, $operation['operationId']]);
            if ($saved !== null) {
                if (!hash_equals($saved['request_hash'], $hash)) {
                    throw new ApiError(409, 'operation_reused', 'Operation identity was already used for different data.');
                }
                return json_decode($saved['result'], true, 64, JSON_THROW_ON_ERROR);
            }
            $current = $this->records->find($userId, $operation['entity'], $operation['id'], forUpdate: true);
            if (($current['revision'] ?? 0) !== $operation['baseRevision']) {
                $result = [
                    'operationId' => $operation['operationId'], 'status' => 'conflict',
                    'current' => $current, 'incoming' => $operation,
                ];
            } else {
                $result = $this->write($actorId, $userId, $operation, $current);
            }
            $this->database->run(
                'INSERT INTO operations (user_id,operation_id,request_hash,result,created_at) VALUES (?,?,?,?,?)',
                [$userId, $operation['operationId'], $hash, Values::canonical($result), $this->clock->now()],
            );
            return $result;
        });
    }

    public function restore(string $actorId, string $userId, string $kind, string $id,
        int $historyRevision, int $expectedRevision, string $operationId): array
    {
        $this->identity($kind, $id);
        if ($historyRevision < 1 || $expectedRevision < 1) {
            throw new ApiError(422, 'invalid_revision', 'Invalid recovery revision.');
        }
        $version = $this->database->one(
            'SELECT payload,deleted FROM record_history WHERE user_id=? AND kind=? AND id=? AND revision=? FOR UPDATE',
            [$userId, $kind, $id, $historyRevision],
        );
        if ($version === null || (bool)$version['deleted']) {
            throw new ApiError(404, 'history_not_found', 'A readable recovery version was not found.');
        }
        $data = json_decode($version['payload'], true, 64, JSON_THROW_ON_ERROR);
        if (in_array($kind, ['task', 'occurrence'], true)) {
            $data['completedOn'] ??= null;
        }
        if ($kind === 'occurrence') {
            $data['cancelled'] ??= false;
        }
        return $this->apply($actorId, $userId, [
            'operationId' => $operationId, 'entity' => $kind, 'id' => $id,
            'baseRevision' => $expectedRevision, 'deleted' => false,
            'data' => $data,
        ]);
    }

    private function write(string $actorId, string $userId, array $operation, ?array $current): array
    {
        $deleted = $operation['deleted'];
        if ($deleted && $current === null) {
            throw new ApiError(404, 'record_not_found', 'Cannot delete a missing record.');
        }
        $kind = $operation['entity'];
        $id = $operation['id'];
        $data = $deleted ? $current['data'] : $this->validator->validate($userId, $kind, $id, $operation['data']);
        // Older clients can send completion or move updates without the cancellation field.
        if (!$deleted && $kind === 'occurrence' && !($current['deleted'] ?? true)
            && ($current['data']['cancelled'] ?? false)
            && !array_key_exists('cancelled', $operation['data'])) {
            $data['cancelled'] = true;
        }
        // An old client omits the date on ordinary edits to a finished record.
        if (!$deleted && in_array($kind, ['task', 'occurrence'], true)) {
            if (($data['completed'] ?? false) !== true || ($data['cancelled'] ?? false)) {
                $data['completedOn'] = null;
            } elseif (!array_key_exists('completedOn', $operation['data'])) {
                if (!($current['deleted'] ?? true) && ($current['data']['completed'] ?? false) === true
                    && array_key_exists('completedOn', $current['data'])) {
                    $data['completedOn'] = $current['data']['completedOn'];
                } else {
                    // Omission means a legacy device does not know the date.
                    unset($data['completedOn']);
                }
            }
        }
        $record = $this->records->save($actorId, $userId, $kind, $id,
            ($current['revision'] ?? 0) + 1, $deleted, $data);
        $this->relationships->afterWrite($actorId, $userId, $kind, $id, $deleted, $data);
        return ['operationId' => $operation['operationId'], 'status' => 'accepted', 'record' => $record];
    }

    private function lockWriter(string $actorId, string $userId): void
    {
        // The account lock serializes content, references, revisions and idempotency.
        $user = $this->database->one('SELECT id,status FROM users WHERE id=? FOR UPDATE', [$userId]);
        if ($user === null) {
            throw new ApiError(404, 'account_not_found', 'Account not found.');
        }
        if ($actorId === $userId) {
            if ($user['status'] !== 'active') {
                throw new ApiError(403, 'account_blocked', 'Account is unavailable.');
            }
            return;
        }
        $actor = $this->database->one('SELECT role,status FROM users WHERE id=? FOR UPDATE', [$actorId]);
        if ($actor === null || $actor['role'] !== 'owner' || $actor['status'] !== 'active') {
            throw new ApiError(403, 'owner_required', 'Owner access is required.');
        }
    }

    private function identity(string $kind, ?string $id = null): void
    {
        try {
            if (!in_array($kind, ['task', 'list', 'note', 'occurrence', 'board_order'], true)) {
                Values::invalid('Unsupported content type.');
            }
            if ($id !== null) {
                Values::id($id, $kind === 'occurrence');
            }
        } catch (InvalidArgumentException $error) {
            throw new ApiError(422, 'invalid_content', $error->getMessage());
        }
    }

    private function pagination(int $limit, int $offset): void
    {
        if ($limit < 1 || $limit > 200 || $offset < 0 || $offset > 1000000) {
            throw new ApiError(422, 'invalid_page', 'Invalid pagination parameters.');
        }
    }
}
