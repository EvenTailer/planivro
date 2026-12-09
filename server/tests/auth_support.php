<?php
declare(strict_types=1);

use Planivro\Administration\OwnerProvisioner;
use Planivro\Administration\OwnerService;
use Planivro\Audit\AuditLogger;
use Planivro\Auth\AccountService;
use Planivro\Auth\AuthConfig;
use Planivro\Auth\Credentials;
use Planivro\Auth\Mailer;
use Planivro\Auth\MfaService;
use Planivro\Auth\Principal;
use Planivro\Auth\RateLimiter;
use Planivro\Auth\SessionService;
use Planivro\Auth\Totp;
use Planivro\Authorization\OwnerPolicy;

final class CaptureMailer implements Mailer
{
    public array $messages = [];
    public bool $fail = false;

    public function send(string $to, string $subject, string $text, ?string $html = null): void
    {
        if ($this->fail) {
            throw new RuntimeException('Simulated transport failure');
        }
        $this->messages[] = compact('to', 'subject', 'text', 'html');
    }

    public function token(string $purpose): string
    {
        foreach (array_reverse($this->messages) as $message) {
            if (preg_match('/#' . $purpose . '=([A-Za-z0-9_-]{43})/', $message['text'], $match)) {
                return $match[1];
            }
        }
        throw new RuntimeException('No captured action token');
    }
}

final class AuthFixture
{
    public const PASSWORD = 'correct horse battery staple';
    public readonly AuthConfig $config;
    public readonly CaptureMailer $mail;
    public readonly RateLimiter $limits;
    public readonly MfaService $mfa;
    public readonly SessionService $sessions;
    public readonly AccountService $accounts;
    public readonly OwnerService $owners;
    public readonly OwnerProvisioner $provisioner;
    public readonly OwnerPolicy $policy;

    public function __construct(bool $registration = true, bool $mailVerified = true, bool $ownerMfaRequired = true)
    {
        $this->config = new AuthConfig(str_repeat('K', 32), $registration, $mailVerified,
            'https://planivro.example', 'hello@planivro.example', 900, 86400, 8192, 1, $ownerMfaRequired);
        $this->mail = new CaptureMailer();
        $this->limits = new RateLimiter(db(), clock());
        $this->mfa = new MfaService(db(), clock(), $this->config, $this->limits);
        $this->sessions = new SessionService(db(), clock(), $this->config, $this->limits, $this->mfa);
        $this->accounts = new AccountService(db(), clock(), $this->config, $this->limits, $this->mail);
        $this->policy = new OwnerPolicy(db(), clock(), $this->config->ownerMfaRequired);
        $this->owners = new OwnerService(db(), clock(), $this->policy, new AuditLogger(db(), clock()), $this->accounts);
        $this->provisioner = new OwnerProvisioner(db(), clock(), $this->config);
    }

    public function user(string $email = 'user@example.com', string $role = 'user'): string
    {
        $id = Credentials::id();
        db()->run('INSERT INTO users (id,email,password_hash,role,status,email_verified_at,created_at)
            VALUES (?,?,?,?,?,?,?)', [$id, $email, Credentials::hash(self::PASSWORD, $this->config),
                $role, 'active', clock()->now(), clock()->now()]);
        return $id;
    }

    public function login(string $email = 'user@example.com', ?string $totp = null): array
    {
        return $this->sessions->login($email, self::PASSWORD, 'Test device', '127.0.0.1', $totp);
    }

    public function owner(): array
    {
        $owner = $this->provisioner->bootstrap('owner@example.com', self::PASSWORD);
        $login = $this->login('owner@example.com');
        $actor = $this->sessions->authenticate($login['accessToken'], true);
        $setup = $this->mfa->setup($actor, self::PASSWORD);
        $this->mfa->confirm($actor, Totp::code($setup['secret'], clock()->now()));
        return [$this->sessions->authenticate($login['accessToken']), $setup['secret'], $login, $owner];
    }

    public function enableRegistration(): Principal
    {
        [$owner] = $this->owner();
        $this->owners->setRegistration($owner, true, 'test-enable-registration');
        return $owner;
    }
}
