<?php
declare(strict_types=1);

namespace Planivro\Auth;

use Planivro\Shared\ApiError;

final class Credentials
{
    public static function email(string $email): string
    {
        $email = strtolower(trim($email));
        if (strlen($email) > 254 || !preg_match('/^[\x21-\x7e]+$/D', $email)
            || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
            throw new ApiError(422, 'invalid_email', 'Enter a valid email address.');
        }
        return $email;
    }

    public static function displayName(mixed $value): string
    {
        if (!is_string($value) || !mb_check_encoding($value, 'UTF-8')) {
            throw new ApiError(422, 'invalid_display_name', 'Enter a name or nickname.');
        }
        $name = preg_replace('/^[\p{Z}\s]+|[\p{Z}\s]+$/u', '', $value);
        if ($name === '' || mb_strlen($name, 'UTF-8') > 60 || preg_match('/\p{C}/u', $value)) {
            throw new ApiError(422, 'invalid_display_name', 'Use a name or nickname of 1 to 60 characters.');
        }
        return $name;
    }

    public static function password(string $password): void
    {
        if (!mb_check_encoding($password, 'UTF-8') || str_contains($password, "\0")
            || strlen($password) > 1024 || mb_strlen($password, 'UTF-8') < 8
            || mb_strlen($password, 'UTF-8') > 128) {
            throw new ApiError(422, 'invalid_password', 'Use a password of 8 to 128 characters.');
        }
    }

    public static function hash(string $password, AuthConfig $config): string
    {
        self::password($password);
        return password_hash($password, PASSWORD_ARGON2ID, [
            'memory_cost' => $config->passwordMemoryKiB,
            'time_cost' => $config->passwordTimeCost,
            'threads' => 1,
        ]);
    }

    public static function verifyOrDummy(string $password, ?string $storedHash, AuthConfig $config): bool
    {
        $matches = password_verify($password, $storedHash ?? self::dummyHash($config));
        return $storedHash !== null && $matches;
    }

    /** A valid PHC envelope makes unknown accounts pay the configured verification cost. */
    public static function dummyHash(AuthConfig $config): string
    {
        $salt = rtrim(base64_encode(hex2bin('000102030405060708090a0b0c0d0e0f')), '=');
        $digest = rtrim(base64_encode(str_repeat("\x42", 32)), '=');
        return '$argon2id$v=19$m=' . $config->passwordMemoryKiB
            . ',t=' . $config->passwordTimeCost . ',p=1$' . $salt . '$' . $digest;
    }

    public static function token(): string
    {
        return rtrim(strtr(base64_encode(random_bytes(32)), '+/', '-_'), '=');
    }

    public static function id(): string
    {
        return bin2hex(random_bytes(16));
    }

    public static function tokenHash(string $token): string
    {
        if (!preg_match('/^[A-Za-z0-9_-]{43}$/D', $token)) {
            throw new ApiError(401, 'invalid_token', 'The token is invalid or has expired.');
        }
        return hash('sha256', $token);
    }

    public static function fields(array $body, array $allowed): void
    {
        if (array_diff(array_keys($body), $allowed)) {
            throw new ApiError(422, 'unknown_fields', 'Unsupported request fields.');
        }
    }
}
