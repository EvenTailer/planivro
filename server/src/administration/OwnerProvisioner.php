<?php
declare(strict_types=1);

namespace Planivro\Administration;

use Planivro\Auth\AuthConfig;
use Planivro\Auth\Credentials;
use Planivro\Shared\ApiError;
use Planivro\Shared\Clock;
use Planivro\Shared\Database;

/** Invoked only from the hosting-controlled CLI, never from public routing. */
final class OwnerProvisioner
{
    public function __construct(
        private readonly Database $db,
        private readonly Clock $clock,
        private readonly AuthConfig $config,
    ) {}

    public function bootstrap(string $email, string $password): array
    {
        return $this->create($email, $password, true);
    }

    public function createAdditional(string $email, string $password): array
    {
        return $this->create($email, $password, false);
    }

    private function create(string $email, string $password, bool $initial): array
    {
        $email = Credentials::email($email);
        $hash = Credentials::hash($password, $this->config);
        return $this->db->transaction(function () use ($email, $hash, $initial) {
            $this->securityLock();
            if ($initial && $this->db->one('SELECT id FROM users WHERE role = ? LIMIT 1', ['owner']) !== null) {
                throw new ApiError(409, 'owner_exists', 'An owner already exists. Use the recovery procedure.');
            }
            if ($this->db->one('SELECT id FROM users WHERE email = ?', [$email]) !== null) {
                throw new ApiError(409, 'email_in_use', 'This email is already registered.');
            }
            $id = Credentials::id();
            $this->db->run('INSERT INTO users (id,email,password_hash,role,status,email_verified_at,created_at)
                VALUES (?,?,?,?,?,?,?)', [$id, $email, $hash, 'owner', 'active', $this->clock->now(), $this->clock->now()]);
            $this->audit($id, $initial ? 'owner.bootstrap' : 'owner.hosting_create');
            return ['id' => $id, 'email' => $email, 'role' => 'owner',
                'requiresMfaEnrollment' => $this->config->ownerMfaRequired];
        });
    }

    public function resetMfa(string $email): void
    {
        $this->recover($email, null);
    }

    public function recover(string $email, ?string $newPassword): void
    {
        $email = Credentials::email($email);
        $hash = $newPassword === null ? null : Credentials::hash($newPassword, $this->config);
        $this->db->transaction(function () use ($email, $hash) {
            $this->securityLock();
            $user = $this->db->one('SELECT id FROM users WHERE email = ? AND role = ? FOR UPDATE', [$email, 'owner']);
            if ($user === null) {
                throw new ApiError(404, 'owner_not_found', 'Owner account not found.');
            }
            $this->db->run('UPDATE users SET mfa_secret_encrypted = NULL,mfa_enabled_at = NULL,
                mfa_last_counter = NULL,status = ? WHERE id = ?', ['active', $user['id']]);
            if ($hash !== null) {
                $this->db->run('UPDATE users SET password_hash = ? WHERE id = ?', [$hash, $user['id']]);
            }
            $this->db->run('UPDATE sessions SET revoked_at = ? WHERE user_id = ?', [$this->clock->now(), $user['id']]);
            $this->db->run('UPDATE action_tokens SET consumed_at = ? WHERE user_id = ? AND consumed_at IS NULL', [
                $this->clock->now(), $user['id'],
            ]);
            $this->audit($user['id'], 'owner.hosting_recovery');
        });
    }

    private function securityLock(): void
    {
        $this->db->one('SELECT value FROM settings WHERE name = ? FOR UPDATE', ['security_lock']);
    }

    private function audit(string $id, string $action): void
    {
        $this->db->run('INSERT INTO audit_events (actor_id,target_user_id,action,resource,request_id,outcome,created_at)
            VALUES (?,?,?,?,?,?,?)', [$id, $id, $action, 'users/' . $id, 'hosting-cli', 'success', $this->clock->now()]);
    }
}
