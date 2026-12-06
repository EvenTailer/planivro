<?php
declare(strict_types=1);

namespace Planivro\Sync;

use Planivro\Shared\Clock;
use Planivro\Shared\ContentValues as Values;
use Planivro\Shared\Database;

final class RecordRepository
{
    public function __construct(private readonly Database $database, private readonly Clock $clock) {}

    public function find(string $userId, string $kind, string $id, bool $forUpdate = false): ?array
    {
        $row = $this->database->one('SELECT * FROM records WHERE user_id = ? AND kind = ? AND id = ?'
            . ($forUpdate ? ' FOR UPDATE' : ''),
            [$userId, $kind, $id]);
        return $row === null ? null : self::decode($row);
    }

    public function save(string $actorId, string $userId, string $kind, string $id,
        int $revision, bool $deleted, array $data): array
    {
        $now = $this->clock->now();
        if (in_array($kind, ['task', 'note'], true)) {
            $data['updatedAt'] = gmdate('Y-m-d\TH:i:s\Z', $now);
        }
        $json = Values::canonical($data);
        $this->database->run(
            'INSERT INTO records (user_id,kind,id,revision,deleted,payload,updated_at) VALUES (?,?,?,?,?,?,?)
             ON DUPLICATE KEY UPDATE revision=VALUES(revision),deleted=VALUES(deleted),payload=VALUES(payload),updated_at=VALUES(updated_at)',
            [$userId, $kind, $id, $revision, $deleted ? 1 : 0, $json, $now],
        );
        $this->database->run('INSERT INTO changes (user_id,kind,id,revision,deleted,payload,created_at) VALUES (?,?,?,?,?,?,?)',
            [$userId, $kind, $id, $revision, $deleted ? 1 : 0, $json, $now]);
        $this->database->run(
            'INSERT INTO record_history (user_id,kind,id,revision,deleted,payload,actor_id,created_at) VALUES (?,?,?,?,?,?,?,?)',
            [$userId, $kind, $id, $revision, $deleted ? 1 : 0, $json, $actorId, $now],
        );
        return ['entity' => $kind, 'id' => $id, 'revision' => $revision, 'deleted' => $deleted, 'data' => $data];
    }

    public static function decode(array $row): array
    {
        return [
            'entity' => $row['kind'], 'id' => $row['id'], 'revision' => (int)$row['revision'],
            'deleted' => (bool)$row['deleted'],
            'data' => json_decode($row['payload'], true, 64, JSON_THROW_ON_ERROR),
        ];
    }
}
