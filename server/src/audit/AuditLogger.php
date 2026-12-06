<?php
declare(strict_types=1);

namespace Planivro\Audit;

use Planivro\Auth\Principal;
use Planivro\Shared\Clock;
use Planivro\Shared\Database;

final class AuditLogger
{
    public function __construct(private readonly Database $db, private readonly Clock $clock) {}

    public function record(Principal $actor, ?string $targetId, string $action, string $resource,
        string $requestId, string $outcome = 'success'): void
    {
        $this->db->run(
            'INSERT INTO audit_events (actor_id,target_user_id,action,resource,request_id,outcome,created_at)
             VALUES (?,?,?,?,?,?,?)',
            [$actor->userId, $targetId, $action, $resource, $requestId, $outcome, $this->clock->now()],
        );
    }
}
