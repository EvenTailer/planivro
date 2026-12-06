<?php
declare(strict_types=1);

require_once __DIR__ . '/auth_support.php';
require_once __DIR__ . '/http_test.php';

use Planivro\Auth\AuthConfig;
use Planivro\Auth\Totp;
use Planivro\Http\ApplicationFactory;

test('optional MFA permits password-only owner login refresh content and recent owner access', function () {
    expect((new AuthConfig(str_repeat('K', 32)))->ownerMfaRequired === false);
    $fixture = new AuthFixture(ownerMfaRequired: false);
    $created = $fixture->provisioner->bootstrap('owner@example.com', AuthFixture::PASSWORD);
    expect($created['requiresMfaEnrollment'] === false);
    $api = ApplicationFactory::create(db(), clock(), $fixture->config);
    $login = apiRequest($api, 'POST', '/auth/login', [
        'email' => 'owner@example.com', 'password' => AuthFixture::PASSWORD, 'deviceName' => 'Password only',
    ]);
    expect($login->status === 200 && $login->body['requiresMfaEnrollment'] === false);
    $token = $login->body['accessToken'];
    expect(apiRequest($api, 'GET', '/auth/me', token: $token)->body['user']['requiresMfaEnrollment'] === false);
    expect(apiRequest($api, 'GET', '/sync/changes', token: $token)->status === 200);
    expect(apiRequest($api, 'GET', '/owner/users', token: $token)->status === 200);
    clock()->timestamp += 301;
    expect(apiRequest($api, 'GET', '/owner/users', token: $token)->status === 403);
    expect(apiRequest($api, 'POST', '/auth/reauthenticate', ['password' => 'incorrect'], $token)->status === 401);
    expect(apiRequest($api, 'POST', '/auth/reauthenticate', ['password' => AuthFixture::PASSWORD], $token)->status === 200);
    expect(apiRequest($api, 'GET', '/owner/users', token: $token)->status === 200);
    $refresh = apiRequest($api, 'POST', '/auth/refresh', ['refreshToken' => $login->body['refreshToken']]);
    expect($refresh->status === 200 && $refresh->body['requiresMfaEnrollment'] === false);
    expect(apiRequest($api, 'GET', '/owner/users', token: $token)->status === 401);
    $fixture->user();
    $userLogin = $fixture->login();
    expect(apiRequest($api, 'GET', '/owner/users', token: $userLogin['accessToken'])->status === 403);
    db()->run('UPDATE users SET status = ? WHERE id = ?', ['blocked', $created['id']]);
    expect(apiRequest($api, 'GET', '/owner/users', token: $refresh->body['accessToken'])->status === 401);
});

test('optional policy preserves code checks for an owner who already enabled MFA', function () {
    $fixture = new AuthFixture(ownerMfaRequired: false);
    [$actor, $secret] = $fixture->owner();
    clock()->timestamp += 31;
    expectError(fn () => $fixture->login('owner@example.com'), 401);
    $fixture->login('owner@example.com', Totp::code($secret, clock()->now()));
    clock()->timestamp += 31;
    expectError(fn () => $fixture->sessions->reauthenticate($actor, AuthFixture::PASSWORD), 401);
    $fixture->sessions->reauthenticate($actor, AuthFixture::PASSWORD, Totp::code($secret, clock()->now()));
});
