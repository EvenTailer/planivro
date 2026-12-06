<?php
declare(strict_types=1);

namespace Planivro\Authorization;

use Planivro\Auth\Principal;
use Planivro\Shared\ApiError;
use Planivro\Shared\Clock;
use Planivro\Shared\Database;

final class OwnerPolicy
{
    public function __construct(
        private readonly Database $db,
        private readonly Clock $clock,
        private readonly bool $requireMfa = false,
    ) {}

    public function requireOwner(Principal $actor): void
    {
        $row = $this->db->one(
            'SELECT u.role,u.status,u.mfa_enabled_at,s.revoked_at,s.access_expires_at,
             s.refresh_expires_at,s.reauthenticated_at,s.mfa_at FROM users u
             JOIN sessions s ON s.user_id = u.id WHERE u.id = ? AND s.id = ?',
            [$actor->userId, $actor->sessionId],
        );
        $now = $this->clock->now();
        if ($row === null || $row['role'] !== 'owner' || $row['status'] !== 'active'
            || $row['revoked_at'] !== null || (int) $row['access_expires_at'] <= $now
            || (int) $row['refresh_expires_at'] <= $now
            || ($this->requireMfa && $row['mfa_enabled_at'] === null)
            || (($this->requireMfa || $row['mfa_enabled_at'] !== null) && $row['mfa_at'] === null)) {
            throw new ApiError(403, 'owner_required', 'Authenticated owner access is required.');
        }
        if ((int) $row['reauthenticated_at'] < $now - 300) {
            throw new ApiError(403, 'reauthentication_required', 'Confirm your credentials again.');
        }
    }
}
