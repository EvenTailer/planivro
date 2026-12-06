<?php
declare(strict_types=1);

namespace Planivro\Http;

use Planivro\Shared\ApiError;
use Planivro\Shared\Request;
use Planivro\Shared\Response;
use Throwable;

final class Api
{
    /** @param list<Route> $routes */
    public function __construct(private readonly array $routes, private readonly string $basePath = '/v1')
    {
        if (!preg_match('#^/(?:[A-Za-z0-9_-]+/)*v1$#D', $basePath)) {
            throw new \InvalidArgumentException('Invalid API base path.');
        }
    }

    public function handle(Request $request): Response
    {
        try {
            if (!str_starts_with($request->path, $this->basePath . '/')) {
                throw new ApiError(404, 'not_found', 'Endpoint not found.');
            }
            $request = new Request(
                $request->method,
                substr($request->path, strlen($this->basePath)),
                $request->body,
                $request->query,
                $request->headers,
                $request->ip,
                $request->requestId,
            );
            if ($request->method === 'GET' && $request->path === '/health') {
                return new Response(['status' => 'ok', 'apiVersion' => 1]);
            }
            foreach ($this->routes as $route) {
                $response = $route->handle($request);
                if ($response !== null) {
                    return $response;
                }
            }
            throw new ApiError(404, 'not_found', 'Endpoint not found.');
        } catch (ApiError $error) {
            return new Response(['error' => [
                'code' => $error->errorCode,
                'message' => $error->getMessage(),
                'details' => $error->details,
                'requestId' => $request->requestId,
            ]], $error->status);
        } catch (Throwable $error) {
            // Exception messages and request bodies can contain credentials or SQL.
            error_log('Planivro ' . $request->requestId . ' ' . get_class($error)
                . ' at ' . basename($error->getFile()) . ':' . $error->getLine());
            return new Response(['error' => [
                'code' => 'service_unavailable',
                'message' => 'The operation could not be completed. Retry safely.',
                'requestId' => $request->requestId,
            ]], 503);
        }
    }
}
