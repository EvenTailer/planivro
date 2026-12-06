<?php
declare(strict_types=1);

spl_autoload_register(static function (string $class): void {
    $prefix = 'Planivro\\';
    if (!str_starts_with($class, $prefix)) {
        return;
    }
    $parts = explode('\\', substr($class, strlen($prefix)));
    $parts[0] = strtolower($parts[0]);
    $file = __DIR__ . '/src/' . implode('/', $parts) . '.php';
    if (is_file($file)) {
        require $file;
    }
});

date_default_timezone_set('UTC');
