<?php
declare(strict_types=1);

namespace Planivro\Auth;

use Planivro\Shared\ApiError;
use Planivro\Shared\Clock;
use Planivro\Shared\Database;

final class SessionService
{
    public function __construct(
        private readonly Database $db,
        private readonly Clock $clock,
        private readonly AuthConfig $config,
        private readonly RateLimiter $limits,
        private readonly MfaService $mfa,
    ) {}

    public function login(string $email, string $password, string $deviceName, string $ip, ?string $totp = null): array
    {
        $this->limits->credentials('login', $email, $ip);
        if (strlen($password) > 1024 || mb_strlen($deviceName) > 120 || trim($deviceName) === '') {
            throw new ApiError(422, 'invalid_login', 'Check the password and device name.');
        }
        try {
            $email = Credentials::email($email);
        } catch (ApiError) {
            Credentials::verifyOrDummy($password, null, $this->config);
            throw $this->invalid();
        }
        return $this->db->transaction(function () use ($email, $password, $deviceName, $totp) {
            $user = $this->db->one('SELECT * FROM users WHERE email = ? FOR UPDATE', [$email]);
            $verified = Credentials::verifyOrDummy($password, $user['password_hash'] ?? null, $this->config);
            if ($user === null || !$verified
                || $user['status'] !== 'active' || $user['email_verified_at'] === null) {
                throw $this->invalid();
            }
            $mfaAt = null;
            if ($user['role'] === 'owner' && $user['mfa_enabled_at'] !== null) {
                $this->mfa->verifyUser($user, $totp);
                $mfaAt = $this->clock->now();
            }
            $sessionId = Credentials::id();
            $access = Credentials::token();
            $refresh = Credentials::token();
            $now = $this->clock->now();
            $this->db->run(
                'INSERT INTO sessions (id,user_id,access_hash,access_expires_at,refresh_expires_at,
                 reauthenticated_at,mfa_at,device_name,created_at) VALUES (?,?,?,?,?,?,?,?,?)',
                [$sessionId, $user['id'], Credentials::tokenHash($access), $now + $this->config->accessTtl,
                    $now + $this->config->refreshTtl, $now, $mfaAt, trim($deviceName), $now],
            );
            $this->storeRefresh($refresh, $sessionId, $now + $this->config->refreshTtl);
            return $this->response($user, $sessionId, $access, $refresh, $mfaAt);
        });
    }

    public function refresh(string $refreshToken, string $ip): array
    {
        $this->limits->hit('refresh:ip:' . $ip, 200);
        $hash = Credentials::tokenHash($refreshToken);
        $identity = $this->db->one(
            'SELECT s.user_id,s.id FROM sessions s JOIN refresh_tokens t ON t.session_id = s.id WHERE t.hash = ?', [$hash],
        );
        if ($identity === null) {
            throw $this->invalid();
        }
        $result = $this->db->transaction(function () use ($hash, $identity) {
            // All security mutations lock user -> session -> credential.
            $user = $this->db->one('SELECT * FROM users WHERE id = ? FOR UPDATE', [$identity['user_id']]);
            $session = $this->db->one('SELECT * FROM sessions WHERE id = ? FOR UPDATE', [$identity['id']]);
            $token = $this->db->one('SELECT * FROM refresh_tokens WHERE hash = ? FOR UPDATE', [$hash]);
            if ($token === null || $session === null || $user === null) {
                return null;
            }
            // A replay must revoke the family durably before an error is returned.
            if ($token['consumed_at'] !== null) {
                $this->db->run('UPDATE sessions SET revoked_at = ? WHERE id = ?', [$this->clock->now(), $session['id']]);
                return null;
            }
            $now = $this->clock->now();
            if ($user['status'] !== 'active' || $user['email_verified_at'] === null
                || $session['revoked_at'] !== null || (int) $token['expires_at'] <= $now
                || (int) $session['refresh_expires_at'] <= $now) {
                return null;
            }
            $access = Credentials::token();
            $refresh = Credentials::token();
            $this->db->run('UPDATE refresh_tokens SET consumed_at = ? WHERE hash = ?', [$now, $hash]);
            $this->db->run('UPDATE sessions SET access_hash = ?, access_expires_at = ? WHERE id = ?', [
                Credentials::tokenHash($access), $now + $this->config->accessTtl, $session['id'],
            ]);
            $this->storeRefresh($refresh, $session['id'], (int) $session['refresh_expires_at']);
            return $this->response($user, $session['id'], $access, $refresh,
                $session['mfa_at'] === null ? null : (int) $session['mfa_at']);
        });
        if ($result === null) {
            throw $this->invalid();
        }
        return $result;
    }

    public function authenticate(string $accessToken, bool $allowMfaEnrollment = false): Principal
    {
        $row = $this->db->one(
            'SELECT u.id,u.email,u.role,u.status,u.email_verified_at,u.mfa_enabled_at,u.display_name,
             s.id AS session_id,s.reauthenticated_at,s.mfa_at,s.revoked_at,
             s.access_expires_at,s.refresh_expires_at FROM users u JOIN sessions s ON s.user_id = u.id
             WHERE s.access_hash = ?', [Credentials::tokenHash($accessToken)],
        );
        if ($row === null || $row['status'] !== 'active' || $row['email_verified_at'] === null
            || $row['revoked_at'] !== null || (int) $row['access_expires_at'] <= $this->clock->now()
            || (int) $row['refresh_expires_at'] <= $this->clock->now()) {
            throw $this->invalid();
        }
        if (!$allowMfaEnrollment && $row['role'] === 'owner'
            && (($this->config->ownerMfaRequired && $row['mfa_enabled_at'] === null)
                || ($row['mfa_enabled_at'] !== null && $row['mfa_at'] === null))) {
            throw new ApiError(403, 'owner_mfa_required', 'Set up or verify owner MFA first.');
        }
        return new Principal($row['id'], $row['session_id'], $row['role'], $row['email'],
            (int) $row['reauthenticated_at'], $row['mfa_at'] === null ? null : (int) $row['mfa_at'],
            $this->config->ownerMfaRequired && $row['role'] === 'owner' && $row['mfa_at'] === null,
            $row['display_name']);
    }

    public function logout(Principal $actor): void
    {
        $this->db->run('UPDATE sessions SET revoked_at = ? WHERE id = ? AND user_id = ?', [
            $this->clock->now(), $actor->sessionId, $actor->userId,
        ]);
    }

    public function reauthenticate(Principal $actor, string $password, ?string $totp = null): array
    {
        $this->limits->hit('reauth:' . $actor->userId, 15);
        return $this->db->transaction(function () use ($actor, $password, $totp) {
            $user = $this->db->one('SELECT * FROM users WHERE id = ? FOR UPDATE', [$actor->userId]);
            $session = $this->db->one('SELECT * FROM sessions WHERE id = ? AND user_id = ? FOR UPDATE', [
                $actor->sessionId, $actor->userId,
            ]);
            if ($user === null || $session === null || $user['status'] !== 'active'
                || $session['revoked_at'] !== null || (int) $session['access_expires_at'] <= $this->clock->now()
                || strlen($password) > 1024 || !password_verify($password, $user['password_hash'])) {
                throw $this->invalid();
            }
            $mfaAt = null;
            if ($user['role'] === 'owner' && ($this->config->ownerMfaRequired || $user['mfa_enabled_at'] !== null)) {
                if ($user['mfa_enabled_at'] === null) {
                    throw new ApiError(403, 'owner_mfa_required', 'Set up owner MFA first.');
                }
                $this->mfa->verifyUser($user, $totp);
                $mfaAt = $this->clock->now();
            }
            $this->db->run('UPDATE sessions SET reauthenticated_at = ?, mfa_at = ? WHERE id = ?', [
                $this->clock->now(), $mfaAt, $actor->sessionId,
            ]);
            return ['reauthenticated' => true];
        });
    }

    public function listSessions(Principal $actor): array
    {
        return $this->db->all(
            'SELECT id,device_name,created_at,access_expires_at,refresh_expires_at,revoked_at
             FROM sessions WHERE user_id = ? ORDER BY created_at DESC LIMIT 100', [$actor->userId],
        );
    }

    public function revokeSession(Principal $actor, string $sessionId): void
    {
        $row = $this->db->one('SELECT id FROM sessions WHERE id = ? AND user_id = ?', [$sessionId, $actor->userId]);
        if ($row === null) {
            throw new ApiError(404, 'session_not_found', 'Session not found.');
        }
        $this->db->run('UPDATE sessions SET revoked_at = ? WHERE id = ? AND user_id = ?', [
            $this->clock->now(), $sessionId, $actor->userId,
        ]);
    }

    private function storeRefresh(string $token, string $sessionId, int $expires): void
    {
        $this->db->run('INSERT INTO refresh_tokens (hash,session_id,expires_at) VALUES (?,?,?)', [
            Credentials::tokenHash($token), $sessionId, $expires,
        ]);
    }

    private function response(array $user, string $sessionId, string $access, string $refresh, ?int $mfaAt): array
    {
        return [
            'accessToken' => $access, 'refreshToken' => $refresh,
            'expiresIn' => $this->config->accessTtl, 'sessionId' => $sessionId,
            'user' => ['id' => $user['id'], 'email' => $user['email'], 'role' => $user['role'],
                'displayName' => $user['display_name'] ?? null],
            'requiresMfaEnrollment' => $this->config->ownerMfaRequired && $user['role'] === 'owner' && $mfaAt === null,
        ];
    }

    private function invalid(): ApiError
    {
        return new ApiError(401, 'invalid_credentials', 'Authentication failed.');
    }
}
