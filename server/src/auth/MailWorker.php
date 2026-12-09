<?php
declare(strict_types=1);

namespace Planivro\Auth;

use Planivro\Shared\Clock;
use Planivro\Shared\Database;

final class MailWorker
{
    public function __construct(
        private readonly Database $db,
        private readonly Clock $clock,
        private readonly AuthConfig $config,
        private readonly Mailer $transport,
    ) {}

    public function run(int $limit = 25): array
    {
        if ($limit < 1 || $limit > 100) {
            throw new \InvalidArgumentException('Invalid mail batch size');
        }
        $counts = ['sent' => 0, 'failed' => 0];
        for ($index = 0; $index < $limit; $index++) {
            $outcome = $this->db->transaction(function () {
                $row = $this->db->one(
                    'SELECT * FROM mail_outbox WHERE sent_at IS NULL AND available_at <= ?
                     ORDER BY created_at,id LIMIT 1 FOR UPDATE', [$this->clock->now()],
                );
                if ($row === null) {
                    return null;
                }
                try {
                    $payload = json_decode(SecretBox::decrypt($row['payload'], $this->config->appKey,
                        'planivro-mail-v1'), true, 16, JSON_THROW_ON_ERROR);
                    $this->transport->send($payload['to'], $payload['subject'], $payload['text'], $payload['html'] ?? null);
                    // Delivery is at least once if SMTP succeeds but the following commit fails.
                    $this->db->run('UPDATE mail_outbox SET sent_at = ?, payload = ? WHERE id = ?', [
                        $this->clock->now(), '', $row['id'],
                    ]);
                    return 'sent';
                } catch (\Throwable) {
                    $attempts = (int) $row['attempts'] + 1;
                    $backoff = min(3600, 30 * (2 ** min($attempts, 7)));
                    $this->db->run('UPDATE mail_outbox SET attempts = ?, available_at = ? WHERE id = ?', [
                        $attempts, $this->clock->now() + $backoff, $row['id'],
                    ]);
                    return 'failed';
                }
            });
            if ($outcome === null) {
                break;
            }
            $counts[$outcome]++;
        }
        return $counts;
    }
}
