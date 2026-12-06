<?php
declare(strict_types=1);

namespace Planivro\Auth;

use Planivro\Shared\ApiError;
use Planivro\Shared\Clock;
use Planivro\Shared\Database;

final class RateLimiter
{
    public function __construct(private readonly Database $db, private readonly Clock $clock) {}

    /** Call outside the protected operation's transaction so failures remain counted. */
    public function hit(string $key, int $limit = 30, int $window = 900): void
    {
        $now = $this->clock->now();
        $hash = hash('sha256', $key);
        $this->db->run(
            'INSERT INTO rate_limits (key_hash, window_start, attempts) VALUES (?, ?, 1)
             ON DUPLICATE KEY UPDATE
             attempts = IF(window_start <= ?, 1, attempts + 1),
             window_start = IF(window_start <= ?, ?, window_start)',
            [$hash, $now, $now - $window, $now - $window, $now],
        );
        $row = $this->db->one('SELECT attempts FROM rate_limits WHERE key_hash = ?', [$hash]);
        if ((int) $row['attempts'] > $limit) {
            throw new ApiError(429, 'rate_limited', 'Too many attempts. Please try again later.');
        }
    }

    public function credentials(string $action, string $email, string $ip): void
    {
        $this->hit($action . ':ip:' . $ip, 100);
        $this->hit($action . ':account:' . strtolower(trim($email)), 15);
    }
}
