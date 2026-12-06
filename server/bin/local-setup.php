<?php
declare(strict_types=1);

require dirname(__DIR__) . '/bootstrap.php';

use Planivro\Administration\OwnerProvisioner;
use Planivro\Auth\Credentials;
use Planivro\Auth\MfaService;
use Planivro\Auth\RateLimiter;
use Planivro\Auth\SessionService;
use Planivro\Auth\Totp;
use Planivro\Http\ApplicationFactory;
use Planivro\Shared\Migrator;
use Planivro\Shared\ServerConfig;
use Planivro\Shared\SystemClock;

// Private development provisioning, never included in HTTP routing.
if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit;
}
$config = ServerConfig::load();
if ($config->text('PLANIVRO_ENV') !== 'local'
    || !preg_match('/dbname=planivro_development(?:;|$)/D', $config->text('PLANIVRO_DB_DSN'))) {
    throw new RuntimeException('Local setup requires the dedicated development database.');
}
$file = getenv('PLANIVRO_LOCAL_ACCOUNTS_FILE');
if (!$file || !is_file($file)) {
    throw new RuntimeException('A private local accounts file is required.');
}
$accounts = json_decode(file_get_contents($file), true, 32, JSON_THROW_ON_ERROR);
$dsn = $config->text('PLANIVRO_DB_DSN');
if ($dsn !== 'mysql:host=127.0.0.1;port=33317;dbname=planivro_development;charset=utf8mb4') {
    throw new RuntimeException('Local provisioning must use the dedicated loopback server.');
}
$admin = new PDO(str_replace('dbname=planivro_development;', '', $dsn),
    $config->text('PLANIVRO_DB_USER'), $config->text('PLANIVRO_DB_PASSWORD'));
$admin->exec('CREATE DATABASE IF NOT EXISTS planivro_development CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci');
$admin = null;
$db = $config->connect();
(new Migrator($db))->migrate(dirname(__DIR__) . '/migrations');
$clock = new SystemClock();
$auth = ApplicationFactory::authConfig($config);
$owner = $db->one('SELECT * FROM users WHERE email = ?', [$accounts['ownerEmail']]);
if ($owner === null) {
    (new OwnerProvisioner($db, $clock, $auth))->bootstrap($accounts['ownerEmail'], $accounts['ownerPassword']);
    $owner = $db->one('SELECT * FROM users WHERE email = ?', [$accounts['ownerEmail']]);
}
if ($owner['role'] !== 'owner') {
    throw new RuntimeException('The local owner identity is already used by another account.');
}
if ($owner['mfa_enabled_at'] === null) {
    $limits = new RateLimiter($db, $clock);
    $mfa = new MfaService($db, $clock, $auth, $limits);
    $sessions = new SessionService($db, $clock, $auth, $limits, $mfa);
    $login = $sessions->login($accounts['ownerEmail'], $accounts['ownerPassword'], 'Local CLI provisioning', '127.0.0.1');
    $actor = $sessions->authenticate($login['accessToken'], true);
    $setup = $mfa->setup($actor, $accounts['ownerPassword']);
    $accounts['ownerTotpSecret'] = $setup['secret'];
    file_put_contents($file, json_encode($accounts, JSON_THROW_ON_ERROR | JSON_PRETTY_PRINT));
    $mfa->confirm($actor, Totp::code($setup['secret'], $clock->now()));
    $sessions->logout($actor);
}
foreach ($accounts['users'] as $account) {
    if ($db->one('SELECT id FROM users WHERE email = ?', [$account['email']]) !== null) {
        continue;
    }
    $db->run('INSERT INTO users(id,email,password_hash,role,status,email_verified_at,created_at)
        VALUES (?,?,?,?,?,?,?)', [Credentials::id(), Credentials::email($account['email']),
        Credentials::hash($account['password'], $auth), 'user', 'active', $clock->now(), $clock->now()]);
}
// Hosting-controlled CLI setup is intentionally separate from public registration.
$db->run("UPDATE settings SET value = '1' WHERE name = 'registration_enabled'");
$instructions = "Локальные тестовые аккаунты Planivro\n\nAPI: http://127.0.0.1:18765/v1\n"
    . "Письма для регистрации и восстановления: http://127.0.0.1:8025\n\n"
    . "Это отдельная база разработки. Учётные записи и пароли не используются на хостинге.\n\n";
foreach ($accounts['users'] as $account) {
    $instructions .= "Логин: " . $account['email'] . "\nПароль: " . $account['password'] . "\n\n";
}
$instructions .= "Существующее локальное пространство приложения сохранено отдельно.\n"
    . "Данные для отдельной проверки владельца и MFA находятся в local-accounts.json рядом с этим файлом.\n";
file_put_contents(dirname($file) . '/LOCAL-TEST-ACCOUNTS.txt', $instructions);
file_put_contents(dirname($file) . '/LOCAL-OWNER-ACCOUNT.txt',
    "Planivro: local development owner only\nAPI: http://127.0.0.1:18765/v1\n\n"
    . "Email: {$accounts['ownerEmail']}\nPassword: {$accounts['ownerPassword']}\n"
    . "Authenticator secret (TOTP, 6 digits, 30 seconds): {$accounts['ownerTotpSecret']}\n\n"
    . "Add this secret to your authenticator, then enter its current code when signing in.\n"
    . "Open Settings / Management after sign-in. Never commit or share this file.\n");
echo "Local development accounts and confirmed owner MFA are ready. No production accounts were changed.\n";
