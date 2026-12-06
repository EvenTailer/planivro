<?php
declare(strict_types=1);

require dirname(__DIR__) . '/bootstrap.php';

use Planivro\Administration\OwnerProvisioner;
use Planivro\Auth\MailWorker;
use Planivro\Auth\NativeMailer;
use Planivro\Http\ApplicationFactory;
use Planivro\Shared\Migrator;
use Planivro\Shared\ServerConfig;
use Planivro\Shared\SystemClock;

if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit;
}

$command = $argv[1] ?? 'help';
if ($command === 'key:generate') {
    echo base64_encode(random_bytes(32)) . PHP_EOL;
    exit;
}
if ($command === 'help') {
    echo "Commands: key:generate, migrate, owner:bootstrap, owner:create, owner:recover --confirm, mail:work\n";
    echo "Owner commands read PLANIVRO_OWNER_EMAIL/PASSWORD from the process environment.\n";
    exit;
}

try {
    $config = ServerConfig::load();
    $db = $config->connect();
    $clock = new SystemClock();
    $auth = ApplicationFactory::authConfig($config);
    switch ($command) {
        case 'migrate':
            echo json_encode(['applied' => (new Migrator($db))->migrate(dirname(__DIR__) . '/migrations')], JSON_THROW_ON_ERROR);
            break;
        case 'owner:bootstrap':
            (new OwnerProvisioner($db, $clock, $auth))->bootstrap(
                getenv('PLANIVRO_OWNER_EMAIL') ?: '', getenv('PLANIVRO_OWNER_PASSWORD') ?: '',
            );
            echo "Owner created. Sign in and complete MFA enrollment before enabling registration.\n";
            break;
        case 'owner:create':
            (new OwnerProvisioner($db, $clock, $auth))->createAdditional(
                getenv('PLANIVRO_OWNER_EMAIL') ?: '', getenv('PLANIVRO_OWNER_PASSWORD') ?: '',
            );
            echo "Additional owner created. Complete MFA enrollment before using privileged routes.\n";
            break;
        case 'owner:recover':
            if (!in_array('--confirm', $argv, true)) {
                throw new RuntimeException('Use --confirm after taking a backup and verifying hosting control.');
            }
            $password = getenv('PLANIVRO_OWNER_PASSWORD');
            (new OwnerProvisioner($db, $clock, $auth))->recover(
                getenv('PLANIVRO_OWNER_EMAIL') ?: '', $password === false ? null : $password,
            );
            echo "Owner access recovered. Sessions revoked; enroll MFA again.\n";
            break;
        case 'mail:work':
            $worker = new MailWorker($db, $clock, $auth, new NativeMailer($auth->mailFrom));
            echo json_encode($worker->run(), JSON_THROW_ON_ERROR) . PHP_EOL;
            break;
        default:
            throw new RuntimeException('Unknown command. Run help.');
    }
} catch (Throwable $error) {
    // Never print PDO/configuration errors containing credentials.
    fwrite(STDERR, 'Command failed (' . get_class($error) . '). Check configuration and the runbook.' . PHP_EOL);
    exit(1);
}
