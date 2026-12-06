<?php
declare(strict_types=1);

namespace Planivro\Auth;

final class SecretBox
{
    public static function encrypt(string $plain, string $key, string $context): string
    {
        $iv = random_bytes(12);
        $encrypted = openssl_encrypt($plain, 'aes-256-gcm', $key, OPENSSL_RAW_DATA, $iv, $tag, $context);
        if ($encrypted === false) {
            throw new \RuntimeException('Secret encryption failed');
        }
        return base64_encode($iv . $tag . $encrypted);
    }

    public static function decrypt(string $value, string $key, string $context): string
    {
        $bytes = base64_decode($value, true);
        if ($bytes === false || strlen($bytes) < 29) {
            throw new \RuntimeException('Invalid encrypted secret');
        }
        $plain = openssl_decrypt(substr($bytes, 28), 'aes-256-gcm', $key, OPENSSL_RAW_DATA,
            substr($bytes, 0, 12), substr($bytes, 12, 16), $context);
        if ($plain === false) {
            throw new \RuntimeException('Invalid encrypted secret');
        }
        return $plain;
    }
}
