<?php
declare(strict_types=1);

namespace Planivro\Http;

use Planivro\Administration\OwnerService;
use Planivro\Audit\AuditLogger;
use Planivro\Auth\AccountService;
use Planivro\Auth\AuthConfig;
use Planivro\Auth\Mailer;
use Planivro\Auth\MfaService;
use Planivro\Auth\OutboxMailer;
use Planivro\Auth\RateLimiter;
use Planivro\Auth\SessionService;
use Planivro\Authorization\OwnerPolicy;
use Planivro\Notes\NoteValidator;
use Planivro\Shared\Clock;
use Planivro\Shared\Database;
use Planivro\Shared\ServerConfig;
use Planivro\Sync\ContentValidator;
use Planivro\Sync\CursorCodec;
use Planivro\Sync\RecordRepository;
use Planivro\Sync\RecordService;
use Planivro\Sync\RelationshipCleanup;
use Planivro\Sync\SyncService;
use Planivro\Tasks\TaskValidator;

final class ApplicationFactory
{
    public static function create(
        Database $db,
        Clock $clock,
        AuthConfig $config,
        string $basePath = '/v1',
        ?Mailer $mailer = null,
    ): Api {
        $limits = new RateLimiter($db, $clock);
        $mfa = new MfaService($db, $clock, $config, $limits);
        $sessions = new SessionService($db, $clock, $config, $limits, $mfa);
        $accounts = new AccountService($db, $clock, $config, $limits,
            $mailer ?? new OutboxMailer($db, $clock, $config));
        $policy = new OwnerPolicy($db, $clock, $config->ownerMfaRequired);
        $audit = new AuditLogger($db, $clock);
        $owners = new OwnerService($db, $clock, $policy, $audit, $accounts);
        $tasks = new TaskValidator();
        $repository = new RecordRepository($db, $clock);
        $records = new RecordService(
            $db, $clock, new ContentValidator($db, $tasks, new NoteValidator()),
            $repository, new RelationshipCleanup($db, $repository, $tasks),
        );
        $sync = new SyncService($db, $records, new CursorCodec($config->appKey));
        return new Api([
            new AuthRoutes($accounts, $sessions, $mfa),
            new SyncRoutes($sessions, $sync),
            new ContentRoutes($sessions, $records),
            new OwnerRoutes($db, $sessions, $owners, $policy, $audit, $records),
        ], $basePath);
    }

    public static function authConfig(ServerConfig $config): AuthConfig
    {
        return new AuthConfig(
            $config->appKey,
            $config->flag('PLANIVRO_REGISTRATION_ENABLED'),
            $config->flag('PLANIVRO_MAIL_DELIVERY_VERIFIED'),
            $config->text('PLANIVRO_APP_URL', 'https://localhost'),
            $config->text('PLANIVRO_MAIL_FROM'),
            ownerMfaRequired: $config->flag('PLANIVRO_OWNER_MFA_REQUIRED'),
        );
    }
}
