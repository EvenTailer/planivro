<?php
declare(strict_types=1);

use Planivro\Shared\ApiError;
use Planivro\Shared\Input;
use Planivro\Shared\Migrator;
use Planivro\Shared\Request;
use Planivro\Shared\ServerConfig;

test('nested transactions roll back their writes without false success', function (): void {
    db()->transaction(function (): void {
        db()->run("INSERT INTO settings(name,value) VALUES ('outer', 'kept')");
        try {
            db()->transaction(function (): void {
                db()->run("INSERT INTO settings(name,value) VALUES ('inner', 'removed')");
                throw new RuntimeException('Injected persistence failure');
            });
        } catch (RuntimeException) {
        }
    });
    expect(db()->one("SELECT value FROM settings WHERE name = 'outer'")['value'] === 'kept');
    expect(db()->one("SELECT value FROM settings WHERE name = 'inner'") === null);
});

test('migrations can be rerun without changing current sync generation', function (): void {
    $before = db()->one("SELECT value FROM settings WHERE name = 'sync_epoch'")['value'];
    expect((new Migrator(db()))->migrate(dirname(__DIR__) . '/migrations') === []);
    expect(db()->one("SELECT value FROM settings WHERE name = 'sync_epoch'")['value'] === $before);
});

test('JSON input rejects arrays, malformed bodies and unknown privilege fields', function (): void {
    expectError(fn () => Request::decodeBody('[]'), 400);
    expectError(fn () => Request::decodeBody('{'), 400);
    expectError(fn () => Input::only(['role' => 'owner'], ['email', 'password']), 422);
    expect(Request::decodeBody('{"email":"user@example.com"}')['email'] === 'user@example.com');
    expectError(fn () => Input::page(['limit' => '0'], 'limit', 100, 200), 422);
    expectError(fn () => Input::page(['limit' => ['100']], 'limit', 100, 200), 422);
    expectError(fn () => Input::integer(['revision' => '1'], 'revision', 0, PHP_INT_MAX), 422);
});

test('private configuration requires a real key and MySQL configuration', function (): void {
    try {
        new ServerConfig(['PLANIVRO_APP_KEY' => 'placeholder']);
        throw new LogicException('Invalid key was accepted');
    } catch (RuntimeException $error) {
        expect(!$error instanceof LogicException);
    }
    $config = new ServerConfig(['PLANIVRO_APP_KEY' => base64_encode(str_repeat('t', 32))]);
    expect(strlen($config->appKey) === 32);
    expect($config->flag('PLANIVRO_REGISTRATION_ENABLED') === false);
});

test('TLS is required outside explicit loopback development and forwarded headers cannot bypass it', function (): void {
    $server = $_SERVER;
    $query = $_GET;
    try {
        $_SERVER = ['REMOTE_ADDR' => '127.0.0.1', 'SERVER_PORT' => '80',
            'REQUEST_URI' => '/v1/health', 'REQUEST_METHOD' => 'GET'];
        $_GET = [];
        expectError(fn () => Request::fromGlobals(), 426, 'https_required');
        expect(Request::fromGlobals(true)->path === '/v1/health');
        $_SERVER['REMOTE_ADDR'] = '192.0.2.10';
        $_SERVER['HTTP_X_FORWARDED_PROTO'] = 'https';
        expectError(fn () => Request::fromGlobals(true), 426, 'https_required');
        $_SERVER['HTTPS'] = 'on';
        expect(Request::fromGlobals()->ip === '192.0.2.10');
    } finally {
        $_SERVER = $server;
        $_GET = $query;
    }
});
