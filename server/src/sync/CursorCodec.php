<?php
declare(strict_types=1);

namespace Planivro\Sync;

use JsonException;
use Planivro\Shared\ApiError;
use Planivro\Shared\ContentValues as Values;

final class CursorCodec
{
    private readonly string $key;

    public function __construct(string $appKey)
    {
        if (strlen($appKey) !== 32) {
            throw new \InvalidArgumentException('Cursor key must contain 32 random bytes.');
        }
        $this->key = hash_hmac('sha256', 'Planivro cursor v1', $appKey, true);
    }

    public function encode(string $userId, string $epoch, int $after): string
    {
        $payload = self::base64(Values::canonical(['user' => $userId, 'epoch' => $epoch, 'after' => $after]));
        return $payload . '.' . self::base64(hash_hmac('sha256', $payload, $this->key, true));
    }

    public function decode(string $cursor, string $userId, string $epoch): int
    {
        if (strlen($cursor) > 1024 || !preg_match('/^([A-Za-z0-9_-]+)\.([A-Za-z0-9_-]+)$/D', $cursor, $parts)) {
            throw new ApiError(422, 'invalid_cursor', 'Invalid synchronization cursor.');
        }
        $expected = self::base64(hash_hmac('sha256', $parts[1], $this->key, true));
        if (!hash_equals($expected, $parts[2])) {
            throw new ApiError(422, 'invalid_cursor', 'Invalid synchronization cursor.');
        }
        try {
            $decoded = base64_decode(strtr($parts[1], '-_', '+/'), true);
            $data = $decoded === false ? null : json_decode($decoded, true, 16, JSON_THROW_ON_ERROR);
        } catch (JsonException) {
            $data = null;
        }
        if (!is_array($data) || !is_string($data['user'] ?? null) || !is_string($data['epoch'] ?? null)
            || !is_int($data['after'] ?? null) || $data['after'] < 0) {
            throw new ApiError(422, 'invalid_cursor', 'Invalid synchronization cursor.');
        }
        if (!hash_equals($userId, $data['user'])) {
            throw new ApiError(403, 'cursor_account_mismatch', 'Cursor belongs to another account.');
        }
        if (!hash_equals($epoch, $data['epoch'])) {
            throw new ApiError(409, 'resync_required', 'Server recovery requires a fresh reconciliation.',
                ['preservePendingChanges' => true]);
        }
        return $data['after'];
    }

    private static function base64(string $value): string
    {
        return rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
    }
}
