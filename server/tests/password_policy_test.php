<?php
declare(strict_types=1);

use Planivro\Auth\Credentials;

test('password policy accepts eight Unicode characters and rejects shorter invalid or oversized input', function () {
    Credentials::password('Abc123!?');
    Credentials::password('пароль12');
    Credentials::password(str_repeat('a', 128));
    foreach (['1234567', str_repeat('a', 129), "abcd\0efgh", "\xFFabcdefgh"] as $invalid) {
        expectError(fn () => Credentials::password($invalid), 422, 'invalid_password');
    }
});
