<?php
declare(strict_types=1);

namespace Planivro\Auth;

use Planivro\Shared\Clock;
use Planivro\Shared\Database;

final class OutboxMailer implements Mailer
{
    public function __construct(
        private readonly Database $db,
        private readonly Clock $clock,
        private readonly AuthConfig $config,
    ) {}

    public function send(string $to, string $subject, string $text): void
    {
        $payload = json_encode(['to' => $to, 'subject' => $subject, 'text' => $text], JSON_THROW_ON_ERROR);
        $encrypted = SecretBox::encrypt($payload, $this->config->appKey, 'planivro-mail-v1');
        $this->db->run('INSERT INTO mail_outbox (id,payload,available_at,created_at) VALUES (?,?,?,?)', [
            Credentials::id(), $encrypted, $this->clock->now(), $this->clock->now(),
        ]);
    }
}
