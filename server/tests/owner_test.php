<?php
declare(strict_types=1);

require_once __DIR__ . '/auth_support.php';

use Planivro\Auth\Principal;
use Planivro\Auth\Totp;

test('hosting creates an additional owner without replacing the original or bypassing MFA', function () {
    $fixture = new AuthFixture();
    $original = $fixture->provisioner->bootstrap('original@example.com', AuthFixture::PASSWORD);
    $created = $fixture->provisioner->createAdditional('second@example.com', 'Abc123!?');
    expect($created['role'] === 'owner' && $created['requiresMfaEnrollment']);
    $row = db()->one('SELECT password_hash,status,email_verified_at FROM users WHERE id = ?', [$created['id']]);
    expect(password_verify('Abc123!?', $row['password_hash']));
    expect($row['status'] === 'active' && $row['email_verified_at'] !== null);
    expect(db()->one('SELECT id FROM users WHERE id = ? AND role = ?', [$original['id'], 'owner']) !== null);
    expect(db()->one('SELECT id FROM audit_events WHERE action = ? AND target_user_id = ?', ['owner.hosting_create', $created['id']]) !== null);
    $login = $fixture->sessions->login('second@example.com', 'Abc123!?', 'Owner test', '127.0.0.1');
    expect($login['requiresMfaEnrollment']);
    expectError(fn () => $fixture->sessions->authenticate($login['accessToken']), 403, 'owner_mfa_required');
    expectError(fn () => $fixture->provisioner->createAdditional('second@example.com', 'Different8!'), 409, 'email_in_use');
    expectError(fn () => $fixture->provisioner->bootstrap('third@example.com', AuthFixture::PASSWORD), 409, 'owner_exists');
});

test('first owner provisioning is hosting-only and requires MFA before privileged access', function () {
    $fixture = new AuthFixture();
    $created = $fixture->provisioner->bootstrap('owner@example.com', AuthFixture::PASSWORD);
    expect($created['role'] === 'owner' && $created['requiresMfaEnrollment']);
    expectError(fn () => $fixture->provisioner->bootstrap('other@example.com', AuthFixture::PASSWORD), 409, 'owner_exists');
    $login = $fixture->login('owner@example.com');
    $limited = $fixture->sessions->authenticate($login['accessToken'], true);
    expectError(fn () => $fixture->sessions->authenticate($login['accessToken']), 403, 'owner_mfa_required');
    expectError(fn () => $fixture->policy->requireOwner($limited), 403, 'owner_required');
    expectError(fn () => $fixture->mfa->setup($limited, 'wrong'), 401);
    $setup = $fixture->mfa->setup($limited, AuthFixture::PASSWORD);
    expect(!str_contains(db()->one('SELECT mfa_secret_encrypted FROM users')['mfa_secret_encrypted'], $setup['secret']));
    $wrong = '000000';
    while (Totp::match($setup['secret'], $wrong, clock()->now(), null) !== null) {
        $wrong = str_pad((string) ((int) $wrong + 1), 6, '0', STR_PAD_LEFT);
    }
    expectError(fn () => $fixture->mfa->confirm($limited, $wrong), 401);
    $fixture->mfa->confirm($limited, Totp::code($setup['secret'], clock()->now()));
    $full = $fixture->sessions->authenticate($login['accessToken']);
    $fixture->policy->requireOwner($full);
    expectError(fn () => $fixture->mfa->setup($full, AuthFixture::PASSWORD), 409, 'mfa_already_enabled');
    expectError(fn () => $fixture->login('owner@example.com', Totp::code($setup['secret'], clock()->now())), 401);
    clock()->timestamp += 31;
    $fixture->login('owner@example.com', Totp::code($setup['secret'], clock()->now()));
});

test('privileged policy rechecks database role status session and recent authentication', function () {
    $fixture = new AuthFixture();
    [$actor, $secret, $login] = $fixture->owner();
    clock()->timestamp += 301;
    expectError(fn () => $fixture->owners->listUsers($actor), 403, 'reauthentication_required');
    $fixture->sessions->reauthenticate($actor, AuthFixture::PASSWORD, Totp::code($secret, clock()->now()));
    $fixture->owners->listUsers($actor);
    db()->run('UPDATE users SET role = ? WHERE id = ?', ['user', $actor->userId]);
    expectError(fn () => $fixture->owners->listUsers($actor), 403, 'owner_required');
    db()->run('UPDATE users SET role = ?,status = ? WHERE id = ?', ['owner', 'blocked', $actor->userId]);
    expectError(fn () => $fixture->sessions->authenticate($login['accessToken']), 401);
    expectError(fn () => $fixture->owners->listUsers($actor), 403);
});

test('last active owner cannot be demoted or blocked and denied writes leave no mutation', function () {
    $fixture = new AuthFixture();
    [$actor] = $fixture->owner();
    expectError(fn () => $fixture->owners->updateUser($actor, $actor->userId, ['role' => 'user'], 'demote'), 409, 'last_owner');
    expectError(fn () => $fixture->owners->updateUser($actor, $actor->userId, ['status' => 'blocked'], 'block'), 409, 'last_owner');
    $current = db()->one('SELECT role,status FROM users WHERE id = ?', [$actor->userId]);
    expect($current === ['role' => 'owner', 'status' => 'active']);
    $fixture->policy->requireOwner($actor);
});

test('owner account changes and revocations are audited and invalidate target sessions', function () {
    $fixture = new AuthFixture();
    [$actor] = $fixture->owner();
    $id = $fixture->user();
    $login = $fixture->login();
    $fixture->owners->updateUser($actor, $id, ['status' => 'blocked'], 'request-block');
    expectError(fn () => $fixture->sessions->authenticate($login['accessToken']), 401);
    expectError(fn () => $fixture->sessions->refresh($login['refreshToken'], '1.1.1.1'), 401);
    $audit = db()->one('SELECT * FROM audit_events WHERE request_id = ?', ['request-block']);
    expect($audit['actor_id'] === $actor->userId && $audit['target_user_id'] === $id && $audit['outcome'] === 'success');
    $fixture->owners->updateUser($actor, $id, ['status' => 'active'], 'request-unblock');
    $new = $fixture->login();
    $fixture->owners->revokeSessions($actor, $id, 'request-revoke');
    expectError(fn () => $fixture->sessions->authenticate($new['accessToken']), 401);
    expect(count($fixture->owners->listAudit($actor)['events']) >= 4);
});

test('a forged owner flag cannot grant administration or expose account secrets', function () {
    $fixture = new AuthFixture();
    [$owner] = $fixture->owner();
    $id = $fixture->user();
    $login = $fixture->login();
    $forged = new Principal($id, $login['sessionId'], 'owner', 'user@example.com', clock()->now(), clock()->now());
    expectError(fn () => $fixture->owners->listUsers($forged), 403);
    expectError(fn () => $fixture->owners->updateUser($forged, $owner->userId, ['status' => 'blocked'], 'forged'), 403);
    $response = json_encode($fixture->owners->listUsers($owner));
    foreach (['password_hash', 'mfa_secret', 'access_hash', 'refreshToken'] as $secret) {
        expect(!str_contains($response, $secret));
    }
    expectError(fn () => $fixture->owners->updateUser($owner, $id, ['password_hash' => 'fake'], 'invalid'), 422);
});

test('hosting recovery revokes tokens resets MFA preserves content and emits audit evidence', function () {
    $fixture = new AuthFixture();
    [$actor, $secret, $login] = $fixture->owner();
    db()->run('UPDATE users SET status = ? WHERE id = ?', ['blocked', $actor->userId]);
    $fixture->provisioner->recover('owner@example.com', 'new owner replacement password');
    expectError(fn () => $fixture->sessions->refresh($login['refreshToken'], '1.1.1.1'), 401);
    $recovered = $fixture->sessions->login('owner@example.com', 'new owner replacement password', 'Recovered', '1.1.1.1');
    expect($recovered['requiresMfaEnrollment']);
    expectError(fn () => $fixture->sessions->authenticate($recovered['accessToken']), 403);
    $user = db()->one('SELECT role,status,mfa_enabled_at,mfa_secret_encrypted FROM users WHERE id = ?', [$actor->userId]);
    expect($user['role'] === 'owner' && $user['status'] === 'active' && $user['mfa_enabled_at'] === null);
    expect($user['mfa_secret_encrypted'] === null);
    expect(db()->one('SELECT id FROM audit_events WHERE action = ?', ['owner.hosting_recovery']) !== null);
});

test('public registration remains disabled when deployment mail verification is false', function () {
    $fixture = new AuthFixture(true, false);
    $fixture->enableRegistration();
    expectError(fn () => $fixture->accounts->register([
        'email' => 'new@example.com', 'password' => AuthFixture::PASSWORD,
    ], '1.1.1.1'), 403, 'registration_closed');
});

test('owner recovery sends a reset to the target and audits the initiating actor', function () {
    $fixture = new AuthFixture();
    [$owner] = $fixture->owner();
    $targetId = $fixture->user();
    $fixture->owners->initiateRecovery($owner, $targetId, 'owner-recovery-request', '1.1.1.1');
    $token = $fixture->mail->token('reset');
    $row = db()->one('SELECT user_id FROM action_tokens WHERE hash = ?', [hash('sha256', $token)]);
    expect($row['user_id'] === $targetId);
    $event = db()->one('SELECT actor_id,target_user_id,action FROM audit_events WHERE request_id = ?', ['owner-recovery-request']);
    expect($event['actor_id'] === $owner->userId && $event['target_user_id'] === $targetId);
    expect($event['action'] === 'user.recovery');
});
