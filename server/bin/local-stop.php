<?php
declare(strict_types=1);

require dirname(__DIR__) . '/bootstrap.php';

use Planivro\Shared\ServerConfig;

if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit;
}
$config = ServerConfig::load();
if ($config->text('PLANIVRO_ENV') !== 'local'
    || $config->text('PLANIVRO_DB_DSN') !== 'mysql:host=127.0.0.1;port=33317;dbname=planivro_development;charset=utf8mb4') {
    throw new RuntimeException('Only the dedicated local development database can be stopped.');
}
$config->connect()->run('SHUTDOWN');
