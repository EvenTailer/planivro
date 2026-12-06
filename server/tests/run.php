<?php
declare(strict_types=1);

require dirname(__DIR__) . '/bootstrap.php';
require __DIR__ . '/support.php';

use Planivro\Shared\Database;
use Planivro\Shared\Migrator;

$dsn = getenv('PLANIVRO_TEST_DB_DSN') ?: '';
if (!preg_match('/^mysql:.*\bdbname=(planivro_test[A-Za-z0-9_]*)(?:;|$)/D', $dsn)) {
    fwrite(STDERR, "Use a dedicated PLANIVRO_TEST_DB_DSN with dbname=planivro_test[...]. Tests delete its contents.\n");
    exit(2);
}

$GLOBALS['planivroDatabase'] = new Database(new PDO(
    $dsn,
    getenv('PLANIVRO_TEST_DB_USER') ?: 'root',
    getenv('PLANIVRO_TEST_DB_PASSWORD') ?: '',
    [PDO::MYSQL_ATTR_MULTI_STATEMENTS => false],
));
$GLOBALS['planivroClock'] = new TestClock();
$GLOBALS['planivroTests'] = [];
(new Migrator(db()))->migrate(dirname(__DIR__) . '/migrations');
$files = glob(__DIR__ . '/*_test.php') ?: [];
sort($files);
foreach ($files as $file) {
    require $file;
}

$failures = 0;
foreach ($GLOBALS['planivroTests'] as [$name, $callback]) {
    try {
        resetDatabase();
        $callback();
        echo "PASS $name\n";
    } catch (Throwable $error) {
        $failures++;
        fwrite(STDERR, "FAIL $name: " . $error->getMessage() . "\n"
            . $error->getFile() . ':' . $error->getLine() . "\n");
    }
}
$total = count($GLOBALS['planivroTests']);
echo ($total - $failures) . "/$total tests passed\n";
exit($failures === 0 && $total > 0 ? 0 : 1);
