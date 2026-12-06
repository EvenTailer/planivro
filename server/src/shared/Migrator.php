<?php
declare(strict_types=1);

namespace Planivro\Shared;

use RuntimeException;

final class Migrator
{
    public function __construct(private readonly Database $database)
    {
    }

    public function migrate(string $directory): array
    {
        // MySQL DDL commits implicitly. An exclusive migration lock and an
        // idempotent first schema allow interrupted setup to be retried safely.
        $lock = $this->database->one("SELECT GET_LOCK('planivro_migrations', 10) AS acquired");
        if ((int) ($lock['acquired'] ?? 0) !== 1) {
            throw new RuntimeException('Another migration is running.');
        }
        $applied = [];
        try {
            $this->database->run('CREATE TABLE IF NOT EXISTS schema_migrations (
                version VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
                applied_at BIGINT NOT NULL
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci');
            $files = glob(rtrim($directory, '/\\') . '/*.sql') ?: [];
            sort($files);
            foreach ($files as $file) {
                $version = basename($file);
                if ($this->database->one('SELECT version FROM schema_migrations WHERE version = ?', [$version])) {
                    continue;
                }
                $sql = file_get_contents($file);
                if ($sql === false) {
                    throw new RuntimeException('Cannot read migration.');
                }
                foreach (preg_split('/;\s*(?:\r?\n|$)/', $sql) as $statement) {
                    if (trim($statement) !== '') {
                        $this->database->run($statement);
                    }
                }
                $this->database->run(
                    'INSERT INTO schema_migrations(version, applied_at) VALUES (?, ?)',
                    [$version, time()],
                );
                $applied[] = $version;
            }
        } finally {
            $this->database->run("SELECT RELEASE_LOCK('planivro_migrations')");
        }
        return $applied;
    }
}
