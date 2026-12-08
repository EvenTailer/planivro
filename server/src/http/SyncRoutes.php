<?php
declare(strict_types=1);

namespace Planivro\Http;

use Planivro\Auth\SessionService;
use Planivro\Shared\ApiError;
use Planivro\Shared\Input;
use Planivro\Shared\Request;
use Planivro\Shared\Response;
use Planivro\Sync\SyncService;

final class SyncRoutes implements Route
{
    public function __construct(
        private readonly SessionService $sessions,
        private readonly SyncService $sync,
    ) {
    }

    public function handle(Request $request): ?Response
    {
        if ($request->method === 'POST' && $request->path === '/sync/push') {
            Input::only($request->body, ['operations']);
            $operations = $request->body['operations'] ?? null;
            if (!is_array($operations) || !array_is_list($operations)) {
                throw new ApiError(422, 'invalid_input', 'operations must be an array.');
            }
            $actor = $this->sessions->authenticate($request->bearerToken());
            return new Response($this->sync->push($actor->userId, $operations));
        }
        if ($request->method === 'GET' && in_array($request->path, ['/sync/changes', '/sync/board-order'], true)) {
            Input::only($request->query, ['cursor', 'limit']);
            Input::only($request->body, []);
            $cursor = isset($request->query['cursor'])
                ? Input::text($request->query, 'cursor', 2048) : null;
            $actor = $this->sessions->authenticate($request->bearerToken());
            return new Response($this->sync->changes(
                $actor->userId, $cursor, Input::page($request->query, 'limit', 100, 200),
                boardOrder: $request->path === '/sync/board-order',
            ));
        }
        return null;
    }
}
