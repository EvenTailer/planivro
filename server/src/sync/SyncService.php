<?php
declare(strict_types=1);

namespace Planivro\Sync;

use Planivro\Shared\ApiError;
use Planivro\Shared\ContentValues as Values;
use Planivro\Shared\Database;

final class SyncService
{
    public function __construct(
        private readonly Database $database,
        private readonly RecordService $records,
        private readonly CursorCodec $cursors,
    ) {}

    public function push(string $userId, array $operations): array
    {
        $this->active($userId);
        if (!array_is_list($operations) || count($operations) < 1 || count($operations) > 100
            || strlen(Values::canonical($operations)) > 2097152) {
            throw new ApiError(422, 'invalid_batch', 'A batch needs 1 to 100 operations and at most 2 MiB.');
        }
        // Validate the envelope before starting any operation. Each operation is
        // atomic; retries keep their identities after a later batch failure.
        foreach ($operations as $operation) {
            if (!is_array($operation)) {
                throw new ApiError(422, 'invalid_operation', 'Expected an operation object.');
            }
            Operation::parse($operation);
        }
        $results = [];
        foreach ($operations as $operation) {
            $results[] = $this->records->apply($userId, $userId, $operation);
        }
        return ['results' => $results];
    }

    public function changes(string $userId, ?string $cursor, int $limit = 100, bool $boardOrder = false): array
    {
        $this->active($userId);
        if ($limit < 1 || $limit > 200) {
            throw new ApiError(422, 'invalid_page', 'Page size must be between 1 and 200.');
        }
        $epoch = $this->database->one("SELECT value FROM settings WHERE name = 'sync_epoch'")['value'];
        $scope = $boardOrder ? 'board-order:' . $userId : $userId;
        $after = $cursor === null ? 0 : $this->cursors->decode($cursor, $scope, $epoch);
        // Keep this feed separate so old clients can still read the content feed.
        $collection = $boardOrder ? "kind = 'board_order'" : "kind <> 'board_order'";
        $page = ContentPage::read($this->database,
            'SELECT change_id,kind,id,revision,deleted,payload FROM changes
             WHERE user_id = ? AND change_id > ? AND ' . $collection .
             ' ORDER BY change_id LIMIT ' . ($limit + 1),
            [$userId, $after], $limit,
        );
        $changes = [];
        foreach ($page['rows'] as $row) {
            $after = (int)$row['change_id'];
            $changes[] = ['sequence' => $after, ...RecordRepository::decode($row)];
        }
        // Advancing to the global maximum could skip an uncommitted own change.
        return [
            'changes' => $changes, 'nextCursor' => $this->cursors->encode($scope, $epoch, $after),
            'hasMore' => $page['hasMore'],
            'supportsOccurrenceCancellation' => true,
            'supportsBoardOrder' => true,
            'supportsCompletionDates' => true,
        ];
    }

    private function active(string $userId): void
    {
        $user = $this->database->one('SELECT status FROM users WHERE id = ?', [$userId]);
        if ($user === null || $user['status'] !== 'active') {
            throw new ApiError(403, 'account_blocked', 'Account is unavailable.');
        }
    }
}
