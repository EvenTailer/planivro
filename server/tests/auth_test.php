<?php
declare(strict_types=1);

require_once __DIR__ . '/auth_support.php';

use Planivro\Auth\Credentials;
use Planivro\Auth\AccountService;
use Planivro\Auth\MailWorker;
use Planivro\Auth\OutboxMailer;
use Planivro\Auth\SecretBox;
use Planivro\Auth\Totp;

test('registration is closed until deployment mail and owner MFA gates are satisfied', function () {
    $fixture = new AuthFixture();
    expectError(fn () => $fixture->accounts->register([
        'email' => 'new@example.com', 'password' => 'tiny',
    ], '1.1.1.1'), 403, 'registration_closed');
    $fixture->provisioner->bootstrap('owner@example.com', AuthFixture::PASSWORD);
    db()->run('UPDATE settings SET value = ? WHERE name = ?', ['1', 'registration_enabled']);
    expectError(fn () => $fixture->accounts->register([
        'email' => 'new@example.com', 'password' => AuthFixture::PASSWORD,
    ], '1.1.1.1'), 403, 'registration_closed');
    expect(db()->one('SELECT id FROM users WHERE email = ?', ['new@example.com']) === null);
});

test('registration normalizes email assigns user rejects privileges and verifies once', function () {
    $fixture = new AuthFixture();
    $fixture->enableRegistration();
    expectError(fn () => $fixture->accounts->register([
        'email' => 'new@example.com', 'password' => AuthFixture::PASSWORD, 'role' => 'owner',
    ], '1.1.1.1'), 422, 'unknown_fields');
    $result = $fixture->accounts->register([
        'email' => '  New@Example.com  ', 'password' => AuthFixture::PASSWORD,
    ], '1.1.1.1');
    $user = db()->one('SELECT * FROM users WHERE email = ?', ['new@example.com']);
    expect($user['role'] === 'user' && $user['email_verified_at'] === null);
    expect(!str_contains(json_encode($result), 'Token'));
    expect(password_verify(AuthFixture::PASSWORD, $user['password_hash']));
    expectError(fn () => $fixture->login('new@example.com'), 401, 'invalid_credentials');
    $token = $fixture->mail->token('verify');
    expect(db()->one('SELECT hash FROM action_tokens')['hash'] !== $token);
    $fixture->accounts->verify($token);
    expectError(fn () => $fixture->accounts->verify($token), 401, 'invalid_token');
    $fixture->login('new@example.com');
    $duplicate = $fixture->accounts->register([
        'email' => 'NEW@example.com', 'password' => 'another long password',
    ], '1.1.1.1');
    expect($duplicate === $result);
    expect((int) db()->one('SELECT COUNT(*) AS total FROM users WHERE email = ?', ['new@example.com'])['total'] === 1);
});

test('action tokens expire and password reset revokes every device and outstanding token', function () {
    $fixture = new AuthFixture();
    $id = $fixture->user();
    $one = $fixture->login();
    $two = $fixture->login();
    $known = $fixture->accounts->forgotPassword('user@example.com', '1.1.1.1');
    $unknown = $fixture->accounts->forgotPassword('absent@example.com', '1.1.1.1');
    expect($known === $unknown);
    $old = $fixture->mail->token('reset');
    $link = 'https://planivro.example/reset-password#reset=' . $old;
    $email = $fixture->mail->messages[0];
    expect($email['subject'] === 'Сброс пароля Planivro');
    expect(str_contains($email['text'], $link));
    expect(str_contains($email['html'], 'href="' . $link . '"'));
    [$headers, $body] = \Planivro\Auth\MailContent::encode($email['text'], $email['html']);
    expect(str_starts_with($headers['Content-Type'], 'multipart/alternative; boundary='));
    expect(str_contains($body, chunk_split(base64_encode($email['text']))));
    expect(str_contains($body, chunk_split(base64_encode($email['html']))));
    clock()->timestamp += 3601;
    expectError(fn () => $fixture->accounts->resetPassword($old, 'a replacement password', '1.1.1.1'), 401, 'invalid_token');
    $fixture->accounts->forgotPassword('user@example.com', '1.1.1.1');
    $current = $fixture->mail->token('reset');
    $fixture->accounts->resetPassword($current, 'a replacement password', '1.1.1.1');
    expectError(fn () => $fixture->accounts->resetPassword($current, 'a replacement password', '1.1.1.1'), 401);
    expectError(fn () => $fixture->sessions->refresh($one['refreshToken'], '1.1.1.1'), 401);
    expectError(fn () => $fixture->sessions->refresh($two['refreshToken'], '1.1.1.1'), 401);
    expect((int) db()->one('SELECT COUNT(*) AS total FROM sessions WHERE user_id = ? AND revoked_at IS NULL', [$id])['total'] === 0);
    $fixture->sessions->login('user@example.com', 'a replacement password', 'Recovered', '1.1.1.1');
});

test('refresh rotation rejects the old access token and durably revokes a replayed family', function () {
    $fixture = new AuthFixture();
    $fixture->user();
    $first = $fixture->login();
    $second = $fixture->sessions->refresh($first['refreshToken'], '1.1.1.1');
    expectError(fn () => $fixture->sessions->authenticate($first['accessToken']), 401);
    $fixture->sessions->authenticate($second['accessToken']);
    expectError(fn () => $fixture->sessions->refresh($first['refreshToken'], '1.1.1.1'), 401);
    expect(db()->one('SELECT revoked_at FROM sessions WHERE id = ?', [$first['sessionId']])['revoked_at'] !== null);
    expectError(fn () => $fixture->sessions->authenticate($second['accessToken']), 401);
    expectError(fn () => $fixture->sessions->refresh($second['refreshToken'], '1.1.1.1'), 401);
});

test('login failures remain counted and account and IP throttles persist across calls', function () {
    $fixture = new AuthFixture();
    $fixture->user();
    for ($index = 0; $index < 15; $index++) {
        expectError(fn () => $fixture->sessions->login('user@example.com', 'wrong', 'Device', '1.1.1.1'), 401);
    }
    expectError(fn () => $fixture->login(), 429, 'rate_limited');
    expect((int) db()->one('SELECT attempts FROM rate_limits WHERE key_hash = ?', [
        hash('sha256', 'login:account:user@example.com'),
    ])['attempts'] === 16);
    clock()->timestamp += 901;
    $fixture->login();
});

test('device sessions are private revocable and sensitive fields are never serialized', function () {
    $fixture = new AuthFixture();
    $fixture->user('first@example.com');
    $fixture->user('second@example.com');
    $first = $fixture->login('first@example.com');
    $second = $fixture->login('second@example.com');
    $actor = $fixture->sessions->authenticate($first['accessToken']);
    expectError(fn () => $fixture->sessions->revokeSession($actor, $second['sessionId']), 404);
    $encoded = json_encode($fixture->sessions->listSessions($actor));
    expect(!str_contains($encoded, 'access_hash') && !str_contains($encoded, 'refresh_tokens'));
    expect(!str_contains($encoded, $second['sessionId']));
    $fixture->sessions->logout($actor);
    expectError(fn () => $fixture->sessions->authenticate($first['accessToken']), 401);
    $fixture->sessions->authenticate($second['accessToken']);
});

test('TOTP matches published RFC6238 SHA1 vectors and rejects counter replay', function () {
    $secret = 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ';
    foreach ([59 => '94287082', 1111111109 => '07081804', 1111111111 => '14050471',
        1234567890 => '89005924', 2000000000 => '69279037', 20000000000 => '65353130'] as $time => $expected) {
        expect(Totp::code($secret, $time, 8) === $expected);
    }
    $now = clock()->now();
    $counter = Totp::match($secret, Totp::code($secret, $now), $now, null);
    expect($counter === intdiv($now, 30));
    expect(Totp::match($secret, Totp::code($secret, $now), $now, $counter) === null);
});

test('encrypted mail survives transport failure retries and erases delivered secrets', function () {
    $fixture = new AuthFixture();
    $queue = new OutboxMailer(db(), clock(), $fixture->config);
    $html = '<p>private-token-and-html</p>';
    $queue->send('user@example.com', 'Verify', 'private-token-and-message', $html);
    $row = db()->one('SELECT * FROM mail_outbox');
    expect(!str_contains($row['payload'], 'private-token'));
    $fixture->mail->fail = true;
    $worker = new MailWorker(db(), clock(), $fixture->config, $fixture->mail);
    expect($worker->run() === ['sent' => 0, 'failed' => 1]);
    expect((int) db()->one('SELECT attempts FROM mail_outbox')['attempts'] === 1);
    expect($worker->run() === ['sent' => 0, 'failed' => 0]);
    $fixture->mail->fail = false;
    clock()->timestamp += 61;
    expect($worker->run() === ['sent' => 1, 'failed' => 0]);
    expect(db()->one('SELECT payload FROM mail_outbox')['payload'] === '');
    expect($fixture->mail->messages[0]['text'] === 'private-token-and-message');
    expect($fixture->mail->messages[0]['html'] === $html);
    $encrypted = SecretBox::encrypt('secret', $fixture->config->appKey, 'test');
    $bytes = base64_decode($encrypted);
    $bytes[20] = chr(ord($bytes[20]) ^ 1);
    try {
        SecretBox::decrypt(base64_encode($bytes), $fixture->config->appKey, 'test');
        throw new LogicException('Tampered encryption was accepted');
    } catch (RuntimeException $error) {
        expect($error->getMessage() === 'Invalid encrypted secret');
    }
});

test('Argon2 passwords preserve characters after bcrypt byte 72 and validate length', function () {
    $fixture = new AuthFixture();
    $password = str_repeat('я', 40) . 'suffix';
    $hash = Credentials::hash($password, $fixture->config);
    expect(password_verify($password, $hash));
    expect(!password_verify(str_repeat('я', 40) . 'other', $hash));
    expectError(fn () => Credentials::hash('short', $fixture->config), 422);
});

test('registration and encrypted verification mail queue commit or roll back together', function () {
    $fixture = new AuthFixture();
    $fixture->enableRegistration();
    $accounts = new AccountService(db(), clock(), $fixture->config, $fixture->limits,
        new OutboxMailer(db(), clock(), $fixture->config));
    db()->run("CREATE TRIGGER reject_mail_queue BEFORE INSERT ON mail_outbox
        FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'queue rejected'");
    try {
        try {
            $accounts->register(['email' => 'queued@example.com', 'password' => AuthFixture::PASSWORD], '1.1.1.1');
            throw new LogicException('Expected queue failure');
        } catch (PDOException) {
            expect(db()->one('SELECT id FROM users WHERE email = ?', ['queued@example.com']) === null);
            expect((int) db()->one('SELECT COUNT(*) AS total FROM action_tokens')['total'] === 0);
        }
    } finally {
        db()->run('DROP TRIGGER reject_mail_queue');
    }
    $accounts->register(['email' => 'queued@example.com', 'password' => AuthFixture::PASSWORD], '1.1.1.1');
    expect(db()->one('SELECT id FROM users WHERE email = ?', ['queued@example.com']) !== null);
    expect((int) db()->one('SELECT COUNT(*) AS total FROM action_tokens')['total'] === 1);
    expect((int) db()->one('SELECT COUNT(*) AS total FROM mail_outbox')['total'] === 1);
    expect($fixture->mail->messages === []);
});

test('unknown login verification uses a valid Argon2 envelope at the configured cost', function () {
    $fixture = new AuthFixture();
    $dummy = Credentials::dummyHash($fixture->config);
    $info = password_get_info($dummy);
    expect($info['algoName'] === 'argon2id');
    expect($info['options']['memory_cost'] === $fixture->config->passwordMemoryKiB);
    expect($info['options']['time_cost'] === $fixture->config->passwordTimeCost);
    expect($info['options']['threads'] === 1);
    expect(!Credentials::verifyOrDummy(AuthFixture::PASSWORD, null, $fixture->config));
    $hash = Credentials::hash(AuthFixture::PASSWORD, $fixture->config);
    expect(Credentials::verifyOrDummy(AuthFixture::PASSWORD, $hash, $fixture->config));
    expect(!Credentials::verifyOrDummy('wrong password', $hash, $fixture->config));
    expectError(fn () => $fixture->sessions->login('missing@example.com', AuthFixture::PASSWORD, 'Device', '1.1.1.1'), 401);
    expectError(fn () => $fixture->sessions->login('invalid email', AuthFixture::PASSWORD, 'Device', '1.1.1.1'), 401);
});
