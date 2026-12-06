<?php
declare(strict_types=1);

use Planivro\Shared\ApiError;
use Planivro\Shared\Clock;
use Planivro\Shared\Database;

final class TestClock implements Clock
{
    public function __construct(public int $timestamp = 1800000000)
    {
    }

    public function now(): int
    {
        return $this->timestamp;
    }
}

function test(string $name, callable $callback): void
{
    $GLOBALS['planivroTests'][] = [$name, $callback];
}

function expect(bool $condition, string $message = 'Expectation failed'): void
{
    if (!$condition) {
        throw new RuntimeException($message);
    }
}

function expectError(callable $callback, int $status, ?string $code = null): ApiError
{
    try {
        $callback();
    } catch (ApiError $error) {
        expect($error->status === $status, "Expected HTTP $status, got {$error->status}: {$error->errorCode}");
        if ($code !== null) {
            expect($error->errorCode === $code, "Expected $code, got {$error->errorCode}");
        }
        return $error;
    }
    throw new RuntimeException("Expected HTTP $status, no exception was raised");
}

function db(): Database
{
    return $GLOBALS['planivroDatabase'];
}

function clock(): TestClock
{
    return $GLOBALS['planivroClock'];
}

function resetDatabase(): void
{
    foreach ([
        'operations', 'changes', 'record_history', 'records', 'refresh_tokens',
        'action_tokens', 'sessions', 'audit_events', 'users', 'rate_limits',
        'mail_outbox', 'settings',
    ] as $table) {
        db()->run('DELETE FROM ' . $table);
    }
    db()->run("INSERT INTO settings (name, value) VALUES
        ('security_lock', '1'), ('registration_enabled', '0'), ('sync_epoch', 'test-epoch')");
    clock()->timestamp = 1800000000;
}
