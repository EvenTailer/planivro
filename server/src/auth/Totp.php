<?php
declare(strict_types=1);

namespace Planivro\Auth;

final class Totp
{
    private const ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

    public static function secret(): string
    {
        $result = '';
        foreach (str_split(random_bytes(32)) as $byte) {
            $result .= self::ALPHABET[ord($byte) & 31];
        }
        return $result;
    }

    public static function code(string $secret, int $timestamp, int $digits = 6): string
    {
        $counter = intdiv($timestamp, 30);
        $binary = pack('N2', intdiv($counter, 4294967296), $counter & 0xffffffff);
        $digest = hash_hmac('sha1', $binary, self::decode($secret), true);
        $offset = ord($digest[19]) & 15;
        $number = unpack('N', substr($digest, $offset, 4))[1] & 0x7fffffff;
        return str_pad((string) ($number % (10 ** $digits)), $digits, '0', STR_PAD_LEFT);
    }

    public static function match(string $secret, string $code, int $now, ?int $lastCounter): ?int
    {
        if (!preg_match('/^\d{6}$/D', $code)) {
            return null;
        }
        $counter = intdiv($now, 30);
        foreach ([$counter, $counter - 1, $counter + 1] as $candidate) {
            if ($candidate < 0 || ($lastCounter !== null && $candidate <= $lastCounter)) {
                continue;
            }
            if (hash_equals(self::code($secret, $candidate * 30), $code)) {
                return $candidate;
            }
        }
        return null;
    }

    private static function decode(string $secret): string
    {
        if (!preg_match('/^[A-Z2-7]+$/D', $secret)) {
            throw new \InvalidArgumentException('Invalid TOTP secret');
        }
        $result = '';
        $buffer = 0;
        $bits = 0;
        foreach (str_split($secret) as $character) {
            $buffer = ($buffer << 5) | strpos(self::ALPHABET, $character);
            $bits += 5;
            if ($bits >= 8) {
                $bits -= 8;
                $result .= chr(($buffer >> $bits) & 255);
                $buffer &= (1 << $bits) - 1;
            }
        }
        return $result;
    }
}
