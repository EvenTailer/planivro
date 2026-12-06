<?php
declare(strict_types=1);

require_once __DIR__ . '/auth_support.php';

use Planivro\Auth\Totp;
use Planivro\Http\Api;
use Planivro\Http\ApplicationFactory;
use Planivro\Shared\Request;
use Planivro\Shared\Response;

function apiRequest(Api $api, string $method, string $path, array $body = [],
    ?string $token = null, array $query = []): Response
{
    return $api->handle(new Request($method, '/v1' . $path, $body, $query,
        $token === null ? [] : ['authorization' => 'Bearer ' . $token],
        '127.0.0.1', 'http-test-request'));
}

function listOperation(string $name, string $operationId = 'list-create', string $id = 'same-record'): array
{
    return ['operationId' => $operationId, 'entity' => 'list', 'id' => $id,
        'baseRevision' => 0, 'deleted' => false,
        'data' => ['id' => $id, 'name' => $name, 'color' => 4283594085]];
}

test('composed HTTP registration verification login refresh and logout work end to end', function (): void {
    $fixture = new AuthFixture();
    $fixture->enableRegistration();
    $api = ApplicationFactory::create(db(), clock(), $fixture->config, mailer: $fixture->mail);
    expect(apiRequest($api, 'GET', '/health')->status === 200, 'Factory must compose every service');
    $credentials = ['email' => 'new@example.com', 'password' => AuthFixture::PASSWORD];
    expect(apiRequest($api, 'POST', '/auth/register', [...$credentials, 'role' => 'owner'])->status === 422);
    expect(apiRequest($api, 'POST', '/auth/register', $credentials)->status === 202);
    $login = [...$credentials, 'deviceName' => 'Windows test'];
    expect(apiRequest($api, 'POST', '/auth/login', $login)->status === 401);
    expect(apiRequest($api, 'POST', '/auth/verify', ['token' => $fixture->mail->token('verify')])->status === 200);
    $response = apiRequest($api, 'POST', '/auth/login', $login);
    expect($response->status === 200, 'Verified account must sign in');
    $token = $response->body['accessToken'];
    $refresh = $response->body['refreshToken'];
    $me = apiRequest($api, 'GET', '/auth/me', token: $token);
    expect($me->body['user']['role'] === 'user');
    expect(!str_contains(json_encode($me->body), 'password_hash'));
    clock()->timestamp += 901;
    expect(apiRequest($api, 'GET', '/auth/me', token: $token)->status === 401);
    $rotated = apiRequest($api, 'POST', '/auth/refresh', ['refreshToken' => $refresh]);
    expect($rotated->status === 200);
    $token = $rotated->body['accessToken'];
    expect(apiRequest($api, 'POST', '/auth/logout', token: $token)->status === 200);
    expect(apiRequest($api, 'GET', '/auth/me', token: $token)->status === 401);
});

test('HTTP content and cursors derive account from authenticated bearer tokens', function (): void {
    $fixture = new AuthFixture();
    $first = $fixture->user('first@example.com');
    $second = $fixture->user('second@example.com');
    $a = $fixture->login('first@example.com')['accessToken'];
    $b = $fixture->login('second@example.com')['accessToken'];
    $api = ApplicationFactory::create(db(), clock(), $fixture->config);
    expect(apiRequest($api, 'GET', '/owner/users')->status === 401);
    expect(apiRequest($api, 'GET', '/owner/users', token: $a)->status === 403);
    expect(apiRequest($api, 'POST', '/sync/push', ['userId' => $second, 'operations' => [listOperation('Private')]], $a)->status === 422);
    expect(apiRequest($api, 'POST', '/sync/push', ['operations' => [listOperation('First only')]], $a)->status === 200);
    expect(apiRequest($api, 'POST', '/sync/push', ['operations' => [listOperation('Second only')]], $b)->status === 200);
    expect(apiRequest($api, 'GET', '/content/list/same-record', token: $a)->body['record']['data']['name'] === 'First only');
    expect(apiRequest($api, 'GET', '/content/list/same-record', token: $b)->body['record']['data']['name'] === 'Second only');
    $feed = apiRequest($api, 'GET', '/sync/changes', token: $a);
    expect($feed->status === 200 && count($feed->body['changes']) === 1);
    expect(apiRequest($api, 'GET', '/sync/changes', token: $b, query: ['cursor' => $feed->body['nextCursor']])->status === 403);
    expect(apiRequest($api, 'GET', '/sync/changes', token: $a, query: ['userId' => $second])->status === 422);
    expect(db()->one("SELECT COUNT(*) AS n FROM audit_events WHERE outcome = 'denied'")['n'] >= 1);
    db()->run('UPDATE users SET status = ? WHERE id = ?', ['blocked', $first]);
    expect(apiRequest($api, 'GET', '/content/list/same-record', token: $a)->status === 401);
});

test('HTTP owner access is explicit audited and requires current MFA and recent reauthentication', function (): void {
    $fixture = new AuthFixture();
    [$actor, $secret, $login] = $fixture->owner();
    $target = $fixture->user();
    $userToken = $fixture->login()['accessToken'];
    $api = ApplicationFactory::create(db(), clock(), $fixture->config, mailer: $fixture->mail);
    $ownerToken = $login['accessToken'];
    $path = '/owner/users/' . $target . '/content/list';
    expect(apiRequest($api, 'POST', $path, listOperation('Managed record'), $userToken)->status === 403);
    expect(apiRequest($api, 'POST', $path, listOperation('Managed record'), $ownerToken)->status === 200);
    expect(apiRequest($api, 'GET', $path . '/same-record', token: $ownerToken)->status === 200);
    expect(count(apiRequest($api, 'GET', '/sync/changes', token: $ownerToken)->body['changes']) === 0);
    expect(count(apiRequest($api, 'GET', '/sync/changes', token: $userToken)->body['changes']) === 1);
    expect(apiRequest($api, 'POST', '/owner/users/' . $target . '/recovery', token: $ownerToken)->status === 202);
    expect(db()->one("SELECT COUNT(*) AS n FROM audit_events WHERE target_user_id = ? AND action = 'user.recovery'", [$target])['n'] === 1);
    clock()->timestamp += 301;
    $stale = apiRequest($api, 'GET', '/owner/users', token: $ownerToken);
    expect($stale->status === 403 && $stale->body['error']['code'] === 'reauthentication_required');
    expect(apiRequest($api, 'POST', '/auth/reauthenticate', [
        'password' => AuthFixture::PASSWORD, 'totp' => Totp::code($secret, clock()->now()),
    ], $ownerToken)->status === 200);
    expect(apiRequest($api, 'GET', '/owner/users', token: $ownerToken)->status === 200);
    expect(apiRequest($api, 'PATCH', '/owner/users/' . $actor->userId, ['role' => 'user'], $ownerToken)->status === 409);
});

test('HTTP storage failure rolls back writes and returns no SQL or credential details', function (): void {
    $fixture = new AuthFixture();
    $fixture->user();
    $token = $fixture->login()['accessToken'];
    $api = ApplicationFactory::create(db(), clock(), $fixture->config);
    db()->run("CREATE TRIGGER http_reject_change BEFORE INSERT ON changes FOR EACH ROW
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'private SQL marker'");
    try {
        $response = apiRequest($api, 'POST', '/sync/push', ['operations' => [listOperation('Keep private')]], $token);
        expect($response->status === 503);
        $json = json_encode($response->body);
        expect(!str_contains($json, 'private SQL marker') && !str_contains($json, $token));
        expect((int) db()->one('SELECT COUNT(*) AS n FROM records')['n'] === 0);
        expect((int) db()->one('SELECT COUNT(*) AS n FROM operations')['n'] === 0);
    } finally {
        db()->run('DROP TRIGGER http_reject_change');
    }
    expect(apiRequest($api, 'POST', '/sync/push', ['operations' => [listOperation('Retry works')]], $token)->status === 200);
});

test('HTTP first-owner MFA enrollment upgrades only a verified password session', function (): void {
    $fixture = new AuthFixture();
    $fixture->provisioner->bootstrap('owner@example.com', AuthFixture::PASSWORD);
    $api = ApplicationFactory::create(db(), clock(), $fixture->config);
    $login = apiRequest($api, 'POST', '/auth/login', [
        'email' => 'owner@example.com', 'password' => AuthFixture::PASSWORD, 'deviceName' => 'Owner enrollment',
    ]);
    expect($login->status === 200 && $login->body['requiresMfaEnrollment'] === true);
    $token = $login->body['accessToken'];
    expect(apiRequest($api, 'GET', '/owner/users', token: $token)->status === 403);
    expect(apiRequest($api, 'GET', '/auth/me', token: $token)->body['user']['requiresMfaEnrollment'] === true);
    expect(apiRequest($api, 'POST', '/auth/mfa/setup', ['password' => 'incorrect'], $token)->status === 401);
    $setup = apiRequest($api, 'POST', '/auth/mfa/setup', ['password' => AuthFixture::PASSWORD], $token);
    expect($setup->status === 200 && isset($setup->body['secret']));
    $confirm = apiRequest($api, 'POST', '/auth/mfa/confirm', [
        'code' => Totp::code($setup->body['secret'], clock()->now()),
    ], $token);
    expect($confirm->status === 200 && $confirm->body['enabled'] === true);
    expect(apiRequest($api, 'GET', '/owner/users', token: $token)->status === 200);
    expect(apiRequest($api, 'GET', '/auth/me', token: $token)->body['user']['requiresMfaEnrollment'] === false);
});
