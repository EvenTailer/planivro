<?php
declare(strict_types=1);

namespace Planivro\Shared;

use DateTimeImmutable;
use InvalidArgumentException;

final class ContentValues
{
    public static function invalid(string $message): never
    {
        throw new InvalidArgumentException($message);
    }

    public static function fields(array $data, array $allowed, array $required = []): void
    {
        if (array_diff(array_keys($data), $allowed) !== [] || array_diff($required, array_keys($data)) !== []) {
            self::invalid('Unknown or missing content fields.');
        }
    }

    public static function text(mixed $value, int $maximum, bool $empty = false): string
    {
        if (!is_string($value) || !mb_check_encoding($value, 'UTF-8')) {
            self::invalid('Expected valid UTF-8 text.');
        }
        $value = trim($value);
        if ((!$empty && $value === '') || mb_strlen($value, 'UTF-8') > $maximum) {
            self::invalid('Text length is outside the supported range.');
        }
        return $value;
    }

    public static function id(mixed $value, bool $occurrence = false): string
    {
        if (!is_string($value) || !preg_match($occurrence
            ? '/^[A-Za-z0-9_-]{1,80}@[0-9]{4}-[0-9]{2}-[0-9]{2}$/D'
            : '/^[A-Za-z0-9_-]{1,80}$/D', $value)) {
            self::invalid('Invalid record identifier.');
        }
        return $value;
    }

    public static function date(mixed $value): ?string
    {
        if ($value === null) {
            return null;
        }
        if (!is_string($value) || !preg_match('/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/D', $value)
            || substr($value, 0, 4) === '0000') {
            self::invalid('Invalid calendar date.');
        }
        $date = DateTimeImmutable::createFromFormat('!Y-m-d', $value);
        if ($date === false || $date->format('Y-m-d') !== $value) {
            self::invalid('Invalid calendar date.');
        }
        return $value;
    }

    public static function instant(mixed $value): ?string
    {
        if ($value === null) {
            return null;
        }
        if (!is_string($value) || !preg_match(
            '/^[0-9]{4}-[0-9]{2}-[0-9]{2}T(?:[01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9](?:\.[0-9]{1,6})?(?:Z|[+-](?:0[0-9]|1[0-4]):[0-5][0-9])$/D',
            $value,
        )) {
            self::invalid('Expected an ISO 8601 timestamp with an offset.');
        }
        self::date(substr($value, 0, 10));
        return $value;
    }

    public static function canonical(mixed $value): string
    {
        return json_encode(self::sort($value), JSON_THROW_ON_ERROR | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    }

    private static function sort(mixed $value): mixed
    {
        if (!is_array($value)) {
            return $value;
        }
        if (!array_is_list($value)) {
            ksort($value);
        }
        foreach ($value as $key => $entry) {
            $value[$key] = self::sort($entry);
        }
        return $value;
    }
}
