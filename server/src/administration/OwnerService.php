<?php
declare(strict_types=1);

namespace Planivro\Administration;

use Planivro\Audit\AuditLogger;
use Planivro\Auth\AccountService;
use Planivro\Auth\Credentials;
use Planivro\Auth\Principal;
use Planivro\Authorization\OwnerPolicy;
use Planivro\Shared\ApiError;
use Planivro\Shared\Clock;
use Planivro\Shared\Database;

final class OwnerService
{
    public function __construct(
        private readonly Database $db,
        private readonly Clock $clock,
        private readonly OwnerPolicy $policy,
        private readonly AuditLogger $audit,
        private readonly AccountService $accounts,
    ) {}

    public function listUsers(Principal $actor, int $limit = 50, int $offset = 0, string $requestId = 'internal'): array
    {
        $this->page($limit, $offset);
        return $this->db->transaction(function () use ($actor, $limit, $offset, $requestId) {
            $this->policy->requireOwner($actor);
            $users = $this->db->all('SELECT id,email,role,status,email_verified_at,mfa_enabled_at,created_at
                FROM users ORDER BY created_at,id LIMIT ' . $limit . ' OFFSET ' . $offset);
            $this->audit->record($actor, null, 'users.list', 'users', $requestId);
            return ['users' => $users, 'offset' => $offset, 'limit' => $limit];
        });
    }

    public function updateUser(Principal $actor, string $targetId, array $changes, string $requestId): array
    {
        Credentials::fields($changes, ['role', 'status']);
        if ($changes === [] || (isset($changes['role']) && !in_array($changes['role'], ['user', 'owner'], true))
            || (isset($changes['status']) && !in_array($changes['status'], ['active', 'blocked'], true))
            || array_filter($changes, static fn ($value) => $value === null)) {
            throw new ApiError(422, 'invalid_user_update', 'Select a valid role or account status.');
        }
        return $this->db->transaction(function () use ($actor, $targetId, $changes, $requestId) {
            $this->securityLock();
            $this->policy->requireOwner($actor);
            $user = $this->user($targetId);
            $role = $changes['role'] ?? $user['role'];
            $status = $changes['status'] ?? $user['status'];
            if ($user['role'] === 'owner' && $user['status'] === 'active'
                && ($role !== 'owner' || $status !== 'active')) {
                $owners = $this->db->one('SELECT COUNT(*) AS total FROM users WHERE role = ? AND status = ?', ['owner', 'active']);
                if ((int) $owners['total'] <= 1) {
                    throw new ApiError(409, 'last_owner', 'The last active owner cannot be removed or blocked.');
                }
            }
            $this->db->run('UPDATE users SET role = ?,status = ? WHERE id = ?', [$role, $status, $targetId]);
            if ($role !== $user['role'] || $status !== $user['status']) {
                $this->db->run('UPDATE sessions SET revoked_at = ? WHERE user_id = ?', [$this->clock->now(), $targetId]);
            }
            $this->audit->record($actor, $targetId, 'user.update', 'users/' . $targetId, $requestId);
            return ['id' => $targetId, 'role' => $role, 'status' => $status];
        });
    }

    public function revokeSessions(Principal $actor, string $targetId, string $requestId): array
    {
        return $this->db->transaction(function () use ($actor, $targetId, $requestId) {
            $this->securityLock();
            $this->policy->requireOwner($actor);
            $this->user($targetId);
            $this->db->run('UPDATE sessions SET revoked_at = ? WHERE user_id = ?', [$this->clock->now(), $targetId]);
            $this->audit->record($actor, $targetId, 'sessions.revoke', 'users/' . $targetId . '/sessions', $requestId);
            return ['revoked' => true];
        });
    }

    public function setRegistration(Principal $actor, bool $enabled, string $requestId): array
    {
        return $this->db->transaction(function () use ($actor, $enabled, $requestId) {
            $this->securityLock();
            $this->policy->requireOwner($actor);
            $this->db->run('UPDATE settings SET value = ? WHERE name = ?', [$enabled ? '1' : '0', 'registration_enabled']);
            $this->audit->record($actor, null, 'registration.update', 'settings/registration_enabled', $requestId);
            return ['registrationEnabled' => $enabled];
        });
    }

    public function initiateRecovery(Principal $actor, string $targetId, string $requestId, string $ip): array
    {
        return $this->db->transaction(function () use ($actor, $targetId, $requestId, $ip) {
            $this->securityLock();
            $this->policy->requireOwner($actor);
            $this->user($targetId);
            $target = $this->db->one('SELECT email FROM users WHERE id = ?', [$targetId]);
            $result = $this->accounts->forgotPassword($target['email'], $ip);
            $this->audit->record($actor, $targetId, 'user.recovery', 'users/' . $targetId, $requestId);
            return $result;
        });
    }

    public function listAudit(Principal $actor, int $limit = 50, int $after = 0): array
    {
        $this->page($limit, $after);
        $this->policy->requireOwner($actor);
        return ['events' => $this->db->all('SELECT id,actor_id,target_user_id,action,resource,request_id,outcome,created_at
            FROM audit_events WHERE id > ? ORDER BY id LIMIT ' . $limit, [$after])];
    }

    private function securityLock(): void
    {
        $this->db->one('SELECT value FROM settings WHERE name = ? FOR UPDATE', ['security_lock']);
    }

    private function user(string $id): array
    {
        $user = $this->db->one('SELECT id,role,status FROM users WHERE id = ? FOR UPDATE', [$id]);
        if ($user === null) {
            throw new ApiError(404, 'user_not_found', 'Account not found.');
        }
        return $user;
    }

    private function page(int $limit, int $offset): void
    {
        if ($limit < 1 || $limit > 100 || $offset < 0 || $offset > 1000000) {
            throw new ApiError(422, 'invalid_page', 'Invalid pagination parameters.');
        }
    }
}
