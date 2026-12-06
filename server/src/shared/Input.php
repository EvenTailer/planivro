<?php
declare(strict_types=1);

namespace Planivro\Shared;

final class Input
{
    public static function only(array $body, array $allowed): void
    {
        if (array_diff(array_keys($body), $allowed) !== []) {
            throw new ApiError(422, 'invalid_input', 'Unknown input fields.');
        }
    }

    public static function text(array $body, string $field, int $max = 1024): string
    {
        $value = $body[$field] ?? null;
        if (!is_string($value) || strlen($value) > $max || str_contains($value, "\0")) {
            throw new ApiError(422, 'invalid_input', 'Invalid ' . $field . '.');
        }
        return $value;
    }

    public static function integer(array $body, string $field, int $min, int $max): int
    {
        $value = $body[$field] ?? null;
        if (!is_int($value) || $value < $min || $value > $max) {
            throw new ApiError(422, 'invalid_input', 'Invalid ' . $field . '.');
        }
        return $value;
    }

    public static function page(array $query, string $field, int $default, int $max): int
    {
        if (!array_key_exists($field, $query)) {
            return $default;
        }
        $value = $query[$field];
        if (!is_string($value) || !preg_match('/^(0|[1-9][0-9]{0,8})$/D', $value)) {
            throw new ApiError(422, 'invalid_input', 'Invalid ' . $field . '.');
        }
        $number = (int) $value;
        if ($number > $max || ($field === 'limit' && $number < 1)) {
            throw new ApiError(422, 'invalid_input', 'Invalid ' . $field . '.');
        }
        return $number;
    }
}
