<?php
declare(strict_types=1);

namespace Planivro\Shared;

use PDO;
use RuntimeException;

final class ServerConfig
{
    public readonly string $appKey;

    public function __construct(private readonly array $values)
    {
        $key = base64_decode($this->text('PLANIVRO_APP_KEY'), true);
        if ($key === false || strlen($key) !== 32) {
            throw new RuntimeException('PLANIVRO_APP_KEY must be a base64-encoded 32-byte key.');
        }
        $this->appKey = $key;
    }

    public static function load(): self
    {
        $file = dirname(__DIR__, 2) . '/config/local.php';
        $values = is_file($file) ? require $file : [];
        if (!is_array($values)) {
            throw new RuntimeException('Invalid private server configuration.');
        }
        foreach ([
            'PLANIVRO_APP_KEY', 'PLANIVRO_DB_DSN', 'PLANIVRO_DB_USER',
            'PLANIVRO_DB_PASSWORD', 'PLANIVRO_ENV', 'PLANIVRO_APP_URL',
            'PLANIVRO_MAIL_FROM', 'PLANIVRO_MAIL_DELIVERY_VERIFIED',
            'PLANIVRO_SMTP_HOST', 'PLANIVRO_SMTP_PASSWORD',
            'PLANIVRO_REGISTRATION_ENABLED', 'PLANIVRO_API_BASE_PATH',
            'PLANIVRO_OWNER_MFA_REQUIRED',
        ] as $name) {
            $value = getenv($name);
            if ($value !== false) {
                $values[$name] = $value;
            }
        }
        return new self($values);
    }

    public function text(string $name, string $default = ''): string
    {
        $value = $this->values[$name] ?? $default;
        if (!is_string($value)) {
            throw new RuntimeException('Invalid configuration value: ' . $name);
        }
        return $value;
    }

    public function flag(string $name): bool
    {
        $value = $this->text($name, '0');
        if (!in_array($value, ['0', '1'], true)) {
            throw new RuntimeException('Boolean configuration must be 0 or 1: ' . $name);
        }
        return $value === '1';
    }

    public function connect(): Database
    {
        $dsn = $this->text('PLANIVRO_DB_DSN');
        if (!str_starts_with($dsn, 'mysql:')) {
            throw new RuntimeException('A MySQL PDO DSN is required.');
        }
        return new Database(new PDO(
            $dsn,
            $this->text('PLANIVRO_DB_USER'),
            $this->text('PLANIVRO_DB_PASSWORD'),
            [PDO::MYSQL_ATTR_MULTI_STATEMENTS => false],
        ));
    }
}
