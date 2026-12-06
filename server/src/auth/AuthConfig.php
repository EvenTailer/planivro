<?php
declare(strict_types=1);

namespace Planivro\Auth;

final class AuthConfig
{
    public function __construct(
        public readonly string $appKey,
        public readonly bool $registrationEnabled = false,
        public readonly bool $mailDeliveryVerified = false,
        public readonly string $appUrl = 'https://localhost',
        public readonly string $mailFrom = '',
        public readonly int $accessTtl = 900,
        public readonly int $refreshTtl = 2592000,
        public readonly int $passwordMemoryKiB = 65536,
        public readonly int $passwordTimeCost = 3,
        public readonly bool $ownerMfaRequired = false,
    ) {
        if (strlen($appKey) !== 32 || $accessTtl < 60 || $refreshTtl <= $accessTtl) {
            throw new \InvalidArgumentException('Invalid authentication configuration');
        }
        if ($passwordMemoryKiB < 8192 || $passwordTimeCost < 1) {
            throw new \InvalidArgumentException('Invalid password hashing configuration');
        }
    }
}
