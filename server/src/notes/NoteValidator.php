<?php
declare(strict_types=1);

namespace Planivro\Notes;

use JsonException;
use Planivro\Shared\ContentValues as Values;

final class NoteValidator
{
    public function validate(array $data, string $id): array
    {
        Values::fields($data, ['id', 'title', 'deltaJson', 'plainText', 'updatedAt'], ['id', 'title', 'deltaJson']);
        if (($data['id'] ?? null) !== $id || !is_string($data['deltaJson']) || strlen($data['deltaJson']) > 262144) {
            Values::invalid('Invalid note identity or document size.');
        }
        Values::instant($data['updatedAt'] ?? null);
        try {
            $document = json_decode($data['deltaJson'], false, 64, JSON_THROW_ON_ERROR);
        } catch (JsonException) {
            Values::invalid('Invalid note document.');
        }
        if (!is_array($document) || !array_is_list($document) || $document === []) {
            Values::invalid('Expected a nonempty Delta document.');
        }
        $text = '';
        foreach ($document as $index => $rawOperation) {
            if (!$rawOperation instanceof \stdClass) {
                Values::invalid('Expected a Delta operation object.');
            }
            $operation = get_object_vars($rawOperation);
            if (!is_string($operation['insert'] ?? null)) {
                Values::invalid('Only text inserts are supported in note documents.');
            }
            Values::fields($operation, ['insert', 'attributes'], ['insert']);
            $rawAttributes = $operation['attributes'] ?? null;
            if ($rawAttributes !== null && !$rawAttributes instanceof \stdClass) {
                Values::invalid('Invalid note formatting.');
            }
            $attributes = $rawAttributes === null ? [] : get_object_vars($rawAttributes);
            foreach ($attributes as $key => $value) {
                if (!$this->attribute($key, $value)) {
                    Values::invalid('Invalid note formatting attribute.');
                }
            }
            if ($attributes === []) {
                unset($operation['attributes']);
            } else {
                $operation['attributes'] = $attributes;
            }
            $document[$index] = $operation;
            $text .= $operation['insert'];
        }
        if (!str_ends_with($text, "\n")) {
            Values::invalid('A note document must end with a newline.');
        }
        return [
            'id' => $id, 'title' => Values::text($data['title'], 300, true) ?: 'Без названия',
            'deltaJson' => Values::canonical($document), 'plainText' => $text,
            'updatedAt' => $data['updatedAt'] ?? null,
        ];
    }

    private function attribute(mixed $key, mixed $value): bool
    {
        if (!is_string($key)) {
            return false;
        }
        if ($value === null) {
            return in_array($key, [
                'bold', 'italic', 'underline', 'strike', 'inline-code', 'blockquote', 'size', 'header',
                'indent', 'list', 'align', 'direction', 'script', 'color', 'background', 'font', 'link', 'code-block',
            ], true);
        }
        if (in_array($key, ['bold', 'italic', 'underline', 'strike', 'inline-code', 'blockquote'], true)) {
            return is_bool($value);
        }
        return match ($key) {
            'size' => in_array($value, ['small', 'large', 'huge'], true)
                || ((is_int($value) || is_float($value) || (is_string($value) && is_numeric($value)))
                    && (float)$value >= 1 && (float)$value <= 512),
            'header' => is_int($value) && $value >= 1 && $value <= 6,
            'indent' => is_int($value) && $value >= 0 && $value <= 8,
            'list' => in_array($value, ['ordered', 'bullet', 'checked', 'unchecked'], true),
            'align' => in_array($value, ['left', 'center', 'right', 'justify'], true),
            'direction' => $value === 'rtl',
            'script' => in_array($value, ['sub', 'super'], true),
            'color', 'background' => $this->color($value),
            'font', 'link' => is_string($value) && mb_strlen($value) <= 2048,
            'code-block' => is_bool($value) || is_string($value),
            default => false,
        };
    }

    private function color(mixed $value): bool
    {
        if (!is_string($value)) {
            return false;
        }
        if (preg_match('/^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/D', $value)) {
            return true;
        }
        if (in_array($value, ['transparent', 'black', 'white'], true)
            || preg_match('/^(?:red|amber|yellow|teal|purple|pink|orange|deepOrange|indigo|lime|green|lightGreen|blue|lightBlue|cyan)(?:Accent)?$/D', $value)
            || in_array($value, ['grey', 'blueGrey', 'brown'], true)
            || preg_match('/^(?:black(?:12|26|38|45|54|87)|white(?:10|12|24|30|38|54|60|70))$/D', $value)) {
            return true;
        }
        if (!preg_match('/^rgba\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(0(?:\.\d+)?|1(?:\.0+)?)\s*\)$/D', $value, $parts)) {
            return false;
        }
        return (int)$parts[1] <= 255 && (int)$parts[2] <= 255 && (int)$parts[3] <= 255;
    }
}
