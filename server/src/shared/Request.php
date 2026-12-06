<?php
declare(strict_types=1);

namespace Planivro\Shared;

use JsonException;
use stdClass;

final class Request
{
    public function __construct(
        public readonly string $method,
        public readonly string $path,
        public readonly array $body = [],
        public readonly array $query = [],
        public readonly array $headers = [],
        public readonly string $ip = '127.0.0.1',
        public readonly string $requestId = '',
    ) {
    }

    public static function fromGlobals(bool $allowLocalHttp = false): self
    {
        $ip = $_SERVER['REMOTE_ADDR'] ?? '';
        $secure = ($_SERVER['HTTPS'] ?? '') === 'on'
            || ($_SERVER['SERVER_PORT'] ?? '') === '443';
        if (!$secure && !($allowLocalHttp && in_array($ip, ['127.0.0.1', '::1'], true))) {
            throw new ApiError(426, 'https_required', 'HTTPS is required.');
        }
        $raw = file_get_contents('php://input', false, null, 0, 2097153);
        if ($raw === false || strlen($raw) > 2097152) {
            throw new ApiError(413, 'body_too_large', 'Request body exceeds 2 MiB.');
        }
        $body = [];
        if ($raw !== '') {
            $type = strtolower(trim(explode(';', $_SERVER['CONTENT_TYPE'] ?? '')[0]));
            if ($type !== 'application/json') {
                throw new ApiError(415, 'json_required', 'Use application/json.');
            }
            $body = self::decodeBody($raw);
        }
        $uri = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH);
        if (!is_string($uri) || preg_match('/%2f|%5c|\x00/i', $uri)) {
            throw new ApiError(400, 'invalid_path', 'Invalid request path.');
        }
        return new self(
            strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET'),
            rtrim($uri, '/') ?: '/',
            $body,
            $_GET,
            ['authorization' => $_SERVER['HTTP_AUTHORIZATION']
                ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? ''],
            $ip,
            bin2hex(random_bytes(12)),
        );
    }

    public static function decodeBody(string $raw): array
    {
        try {
            $object = json_decode($raw, false, 64, JSON_THROW_ON_ERROR);
            if (!$object instanceof stdClass) {
                throw new ApiError(400, 'invalid_json', 'The body must be a JSON object.');
            }
            return json_decode($raw, true, 64, JSON_THROW_ON_ERROR);
        } catch (JsonException) {
            throw new ApiError(400, 'invalid_json', 'Invalid JSON body.');
        }
    }

    public function bearerToken(): string
    {
        $header = $this->headers['authorization'] ?? '';
        if (!is_string($header) || !preg_match('/^Bearer ([A-Za-z0-9_\-]{32,128})$/Di', $header, $match)) {
            throw new ApiError(401, 'authentication_required', 'Sign in to continue.');
        }
        return $match[1];
    }
}
