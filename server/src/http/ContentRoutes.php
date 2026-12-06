<?php
declare(strict_types=1);

namespace Planivro\Http;

use Planivro\Auth\SessionService;
use Planivro\Shared\ApiError;
use Planivro\Shared\Input;
use Planivro\Shared\Request;
use Planivro\Shared\Response;
use Planivro\Sync\RecordService;

final class ContentRoutes implements Route
{
    public function __construct(
        private readonly SessionService $sessions,
        private readonly RecordService $records,
    ) {
    }

    public function handle(Request $request): ?Response
    {
        if (!preg_match('#^/content/(task|list|note|occurrence)(?:/([A-Za-z0-9_@.:-]{1,160}))?(?:/(history|restore))?$#D', $request->path, $match)) {
            return null;
        }
        $actor = $this->sessions->authenticate($request->bearerToken());
        $kind = $match[1];
        $id = $match[2] ?? null;
        $action = $match[3] ?? '';
        if ($request->method === 'GET' && $action !== 'restore') {
            Input::only($request->body, []);
            Input::only($request->query, ['limit', 'offset']);
            $limit = Input::page($request->query, 'limit', 100, 100);
            $offset = Input::page($request->query, 'offset', 0, 1000000);
            if ($id === null) {
                return new Response($this->records->list($actor->userId, $kind, $limit, $offset));
            }
            return new Response($action === 'history'
                ? $this->records->history($actor->userId, $kind, $id, $limit, $offset)
                : ['record' => $this->records->get($actor->userId, $kind, $id)]);
        }
        if ($request->method === 'POST' && $id !== null && $action === 'restore') {
            Input::only($request->body, ['historyRevision', 'expectedRevision', 'operationId']);
            return new Response($this->records->restore(
                $actor->userId, $actor->userId, $kind, $id,
                Input::integer($request->body, 'historyRevision', 1, PHP_INT_MAX),
                Input::integer($request->body, 'expectedRevision', 0, PHP_INT_MAX),
                Input::text($request->body, 'operationId', 80),
            ));
        }
        throw new ApiError(404, 'not_found', 'Endpoint not found.');
    }
}
