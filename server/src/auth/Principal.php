<?php
declare(strict_types=1);

namespace Planivro\Auth;

final class Principal
{
    public function __construct(
        public readonly string $userId,
        public readonly string $sessionId,
        public readonly string $role,
        public readonly string $email,
        public readonly int $reauthenticatedAt,
        public readonly ?int $mfaAt,
        public readonly bool $requiresMfaEnrollment = false,
        public readonly ?string $displayName = null,
    ) {}

    public function toArray(): array
    {
        return [
            'id' => $this->userId,
            'email' => $this->email,
            'role' => $this->role,
            'displayName' => $this->displayName,
            'requiresMfaEnrollment' => $this->requiresMfaEnrollment,
        ];
    }
}
