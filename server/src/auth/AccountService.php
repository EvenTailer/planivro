<?php
declare(strict_types=1);

namespace Planivro\Auth;

use Planivro\Shared\ApiError;
use Planivro\Shared\Clock;
use Planivro\Shared\Database;

final class AccountService
{
    private const ACCEPTED = ['message' => 'If applicable, instructions will be sent to your email.'];

    public function __construct(
        private readonly Database $db,
        private readonly Clock $clock,
        private readonly AuthConfig $config,
        private readonly RateLimiter $limits,
        private readonly Mailer $mailer,
    ) {}

    public function register(array $body, string $ip): array
    {
        Credentials::fields($body, ['email', 'password', 'displayName']);
        if (!is_string($body['email'] ?? null) || !is_string($body['password'] ?? null)) {
            throw new ApiError(422, 'invalid_registration', 'Email and password are required.');
        }
        $email = Credentials::email($body['email']);
        $name = array_key_exists('displayName', $body) ? Credentials::displayName($body['displayName']) : null;
        $this->limits->credentials('register', $email, $ip);
        $this->requireRegistration();
        $passwordHash = Credentials::hash($body['password'], $this->config);
        return $this->db->transaction(function () use ($email, $passwordHash, $name) {
            $this->db->one('SELECT value FROM settings WHERE name = ? FOR UPDATE', ['security_lock']);
            // Recheck after hashing: an owner may have closed enrollment in the meantime.
            $this->requireRegistration();
            $existing = $this->db->one('SELECT id FROM users WHERE email = ?', [$email]);
            if ($existing !== null) {
                return self::ACCEPTED;
            }
            $id = Credentials::id();
            $this->db->run(
                'INSERT INTO users (id,email,password_hash,role,status,created_at,display_name) VALUES (?,?,?,?,?,?,?)',
                [$id, $email, $passwordHash, 'user', 'active', $this->clock->now(), $name],
            );
            $this->sendToken($id, $email, 'verify', 86400);
            return self::ACCEPTED;
        });
    }

    public function updateProfile(Principal $actor, array $body): array
    {
        Credentials::fields($body, ['displayName']);
        $name = Credentials::displayName($body['displayName'] ?? null);
        $this->limits->hit('profile:' . $actor->userId, 30);
        return $this->db->transaction(function () use ($actor, $name) {
            $user = $this->db->one('SELECT status FROM users WHERE id = ? FOR UPDATE', [$actor->userId]);
            if ($user === null || $user['status'] !== 'active') {
                throw new ApiError(401, 'invalid_credentials', 'Authentication failed.');
            }
            $this->db->run('UPDATE users SET display_name = ? WHERE id = ?', [$name, $actor->userId]);
            return ['displayName' => $name];
        });
    }

    public function verify(string $token): array
    {
        return $this->db->transaction(function () use ($token) {
            $row = $this->consume($token, 'verify');
            $this->db->run('UPDATE users SET email_verified_at = COALESCE(email_verified_at, ?) WHERE id = ?', [
                $this->clock->now(), $row['user_id'],
            ]);
            return ['verified' => true];
        });
    }

    public function forgotPassword(string $email, string $ip): array
    {
        $this->limits->credentials('recovery', $email, $ip);
        if (!$this->config->mailDeliveryVerified) {
            throw new ApiError(503, 'mail_unavailable', 'Email recovery is not configured.');
        }
        try {
            $email = Credentials::email($email);
        } catch (ApiError) {
            return self::ACCEPTED;
        }
        return $this->db->transaction(function () use ($email) {
            $user = $this->db->one('SELECT id FROM users WHERE email = ? FOR UPDATE', [$email]);
            if ($user !== null) {
                $this->sendToken($user['id'], $email, 'reset', 3600);
            }
            return self::ACCEPTED;
        });
    }

    public function resetPassword(string $token, string $password, string $ip): array
    {
        $this->limits->hit('reset:ip:' . $ip, 30);
        $passwordHash = Credentials::hash($password, $this->config);
        return $this->db->transaction(function () use ($token, $passwordHash) {
            $row = $this->consume($token, 'reset');
            $now = $this->clock->now();
            $this->db->run('UPDATE users SET password_hash = ?, email_verified_at = COALESCE(email_verified_at, ?) WHERE id = ?', [
                $passwordHash, $now, $row['user_id'],
            ]);
            $this->db->run('UPDATE sessions SET revoked_at = ? WHERE user_id = ?', [$now, $row['user_id']]);
            $this->db->run('UPDATE action_tokens SET consumed_at = ? WHERE user_id = ? AND consumed_at IS NULL', [
                $now, $row['user_id'],
            ]);
            return ['reset' => true];
        });
    }

    private function consume(string $token, string $purpose): array
    {
        $hash = Credentials::tokenHash($token);
        $identity = $this->db->one('SELECT user_id FROM action_tokens WHERE hash = ?', [$hash]);
        if ($identity !== null) {
            $this->db->one('SELECT id FROM users WHERE id = ? FOR UPDATE', [$identity['user_id']]);
        }
        $row = $this->db->one('SELECT * FROM action_tokens WHERE hash = ? FOR UPDATE', [$hash]);
        if ($row === null || $row['purpose'] !== $purpose || $row['consumed_at'] !== null
            || (int) $row['expires_at'] <= $this->clock->now()) {
            throw new ApiError(401, 'invalid_token', 'The token is invalid or has expired.');
        }
        $this->db->run('UPDATE action_tokens SET consumed_at = ? WHERE hash = ?', [$this->clock->now(), $hash]);
        return $row;
    }

    private function sendToken(string $userId, string $email, string $purpose, int $ttl): void
    {
        $token = Credentials::token();
        $this->db->run('INSERT INTO action_tokens (hash,user_id,purpose,expires_at) VALUES (?,?,?,?)', [
            Credentials::tokenHash($token), $userId, $purpose, $this->clock->now() + $ttl,
        ]);
        $path = $purpose === 'reset' ? '/reset-password' : '/';
        $link = rtrim($this->config->appUrl, '/') . $path . '#' . $purpose . '=' . $token;
        if ($purpose === 'reset') {
            ResetPasswordMessage::send($this->mailer, $email, $link);
            return;
        }
        $subject = 'Verify your Planivro email';
        $this->mailer->send($email, $subject,
            $subject . ". Open this link in the Planivro account flow:\n" . $link
            . "\nIf you did not request this, ignore the message.\n");
    }

    private function requireRegistration(): void
    {
        if (!$this->config->registrationEnabled || !$this->config->mailDeliveryVerified) {
            throw new ApiError(403, 'registration_closed', 'Registration is currently closed.');
        }
        $setting = $this->db->one('SELECT value FROM settings WHERE name = ?', ['registration_enabled']);
        if ($setting === null || $setting['value'] !== '1') {
            throw new ApiError(403, 'registration_closed', 'Registration is currently closed.');
        }
        $owner = $this->db->one(
            'SELECT id FROM users WHERE role = ? AND status = ?'
                . ($this->config->ownerMfaRequired ? ' AND mfa_enabled_at IS NOT NULL' : '') . ' LIMIT 1',
            ['owner', 'active'],
        );
        if ($owner === null) {
            throw new ApiError(403, 'registration_closed', 'Registration is currently closed.');
        }
    }
}
