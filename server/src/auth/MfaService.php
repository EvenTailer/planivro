<?php
declare(strict_types=1);

namespace Planivro\Auth;

use Planivro\Shared\ApiError;
use Planivro\Shared\Clock;
use Planivro\Shared\Database;

final class MfaService
{
    public function __construct(
        private readonly Database $db,
        private readonly Clock $clock,
        private readonly AuthConfig $config,
        private readonly RateLimiter $limits,
    ) {}

    public function setup(Principal $actor, string $password): array
    {
        $this->limits->hit('mfa-setup:' . $actor->userId, 10);
        return $this->db->transaction(function () use ($actor, $password) {
            $user = $this->enrollingOwner($actor);
            if (!password_verify($password, $user['password_hash'])) {
                throw new ApiError(401, 'invalid_credentials', 'Authentication failed.');
            }
            if ($user['mfa_enabled_at'] !== null) {
                throw new ApiError(409, 'mfa_already_enabled', 'MFA is already configured.');
            }
            $secret = $user['mfa_secret_encrypted'] === null
                ? Totp::secret() : $this->decrypt($user['mfa_secret_encrypted']);
            $this->db->run('UPDATE users SET mfa_secret_encrypted = ? WHERE id = ?', [
                $this->encrypt($secret), $actor->userId,
            ]);
            return [
                'secret' => $secret,
                'uri' => 'otpauth://totp/' . rawurlencode('Planivro:' . $user['email'])
                    . '?secret=' . $secret . '&issuer=Planivro&algorithm=SHA1&digits=6&period=30',
            ];
        });
    }

    public function confirm(Principal $actor, string $code): array
    {
        $this->limits->hit('mfa-confirm:' . $actor->userId, 10);
        return $this->db->transaction(function () use ($actor, $code) {
            $user = $this->enrollingOwner($actor);
            if ($user['mfa_enabled_at'] !== null || $user['mfa_secret_encrypted'] === null) {
                throw new ApiError(409, 'mfa_not_pending', 'Start MFA enrollment first.');
            }
            $this->verifyUser($user, $code);
            $now = $this->clock->now();
            $this->db->run('UPDATE users SET mfa_enabled_at = ? WHERE id = ?', [$now, $actor->userId]);
            $this->db->run('UPDATE sessions SET mfa_at = ?, reauthenticated_at = ? WHERE id = ?', [
                $now, $now, $actor->sessionId,
            ]);
            return ['enabled' => true];
        });
    }

    /** The caller holds the user row lock and commits this counter with authentication. */
    public function verifyUser(array $user, ?string $code): void
    {
        $last = $user['mfa_last_counter'] === null ? null : (int) $user['mfa_last_counter'];
        $counter = $user['mfa_secret_encrypted'] === null ? null : Totp::match(
            $this->decrypt($user['mfa_secret_encrypted']), $code ?? '', $this->clock->now(), $last,
        );
        if ($counter === null) {
            throw new ApiError(401, 'invalid_credentials', 'Authentication failed.');
        }
        $this->db->run('UPDATE users SET mfa_last_counter = ? WHERE id = ?', [$counter, $user['id']]);
    }

    private function enrollingOwner(Principal $actor): array
    {
        $row = $this->db->one(
            'SELECT u.* FROM users u JOIN sessions s ON s.user_id = u.id
             WHERE u.id = ? AND s.id = ? AND u.role = ? AND u.status = ?
             AND s.revoked_at IS NULL AND s.access_expires_at > ?
             AND s.reauthenticated_at >= ? FOR UPDATE',
            [$actor->userId, $actor->sessionId, 'owner', 'active', $this->clock->now(), $this->clock->now() - 300],
        );
        if ($row === null) {
            throw new ApiError(403, 'recent_owner_auth_required', 'Recent owner authentication is required.');
        }
        return $row;
    }

    private function encrypt(string $secret): string
    {
        return SecretBox::encrypt($secret, $this->config->appKey, 'planivro-totp-v1');
    }

    private function decrypt(string $encrypted): string
    {
        return SecretBox::decrypt($encrypted, $this->config->appKey, 'planivro-totp-v1');
    }
}
