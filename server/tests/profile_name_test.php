<?php
declare(strict_types=1);

require_once __DIR__ . '/http_test.php';

use Planivro\Http\ApplicationFactory;

test('profile name survives registration login refresh and authenticated editing', function () {
    $fixture = new AuthFixture();
    $fixture->enableRegistration();
    $fixture->accounts->register(['email' => 'named@example.com', 'password' => AuthFixture::PASSWORD,
        'displayName' => '  Алекс  '], '127.0.0.1');
    $fixture->accounts->verify($fixture->mail->token('verify'));
    $login = $fixture->login('named@example.com');
    expect($login['user']['displayName'] === 'Алекс');
    $refreshed = $fixture->sessions->refresh($login['refreshToken'], '127.0.0.1');
    expect($refreshed['user']['displayName'] === 'Алекс');
    $api = ApplicationFactory::create(db(), clock(), $fixture->config);
    $token = $refreshed['accessToken'];
    $updated = apiRequest($api, 'PATCH', '/auth/profile', ['displayName' => '  Alex Studio  '], $token);
    expect($updated->status === 200 && $updated->body['displayName'] === 'Alex Studio');
    $me = apiRequest($api, 'GET', '/auth/me', token: $token);
    expect($me->body['user']['displayName'] === 'Alex Studio');
    expect($fixture->login('named@example.com')['user']['displayName'] === 'Alex Studio');
});

test('profile editing rejects cross-account fields invalid names and unauthenticated requests', function () {
    $fixture = new AuthFixture();
    $first = $fixture->user();
    $second = $fixture->user('second@example.com');
    $token = $fixture->login()['accessToken'];
    $api = ApplicationFactory::create(db(), clock(), $fixture->config);
    expect(apiRequest($api, 'PATCH', '/auth/profile', ['displayName' => 'Имя'])->status === 401);
    foreach (['', '   ', "\u{00A0}", str_repeat('я', 61), "bad\nname", "\0Name", ['name'], null] as $invalid) {
        expect(apiRequest($api, 'PATCH', '/auth/profile', ['displayName' => $invalid], $token)->status === 422);
    }
    foreach (['id' => $second, 'role' => 'owner', 'email' => 'other@example.com'] as $field => $value) {
        expect(apiRequest($api, 'PATCH', '/auth/profile', ['displayName' => 'Имя', $field => $value], $token)->status === 422);
    }
    expect(db()->one('SELECT display_name FROM users WHERE id = ?', [$first])['display_name'] === null);
    expect(db()->one('SELECT display_name FROM users WHERE id = ?', [$second])['display_name'] === null);
    expect(apiRequest($api, 'PATCH', '/auth/profile', ['displayName' => str_repeat('я', 60)], $token)->status === 200);
});

test('profile migration retry preserves existing users and legacy login without a name', function () {
    $fixture = new AuthFixture();
    $id = $fixture->user();
    $before = db()->one('SELECT id,email,password_hash FROM users WHERE id = ?', [$id]);
    $sql = file_get_contents(dirname(__DIR__) . '/migrations/002_profile_name.sql');
    foreach (preg_split('/;\s*(?:\r?\n|$)/', $sql) as $statement) {
        if (trim($statement) !== '') { db()->run($statement); }
    }
    expect(db()->one('SELECT id,email,password_hash FROM users WHERE id = ?', [$id]) === $before);
    expect($fixture->login()['user']['displayName'] === null);
});
