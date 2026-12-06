<?php
declare(strict_types=1);

namespace Planivro\Http;

use Planivro\Administration\OwnerService;
use Planivro\Audit\AuditLogger;
use Planivro\Auth\Principal;
use Planivro\Auth\SessionService;
use Planivro\Authorization\OwnerPolicy;
use Planivro\Shared\ApiError;
use Planivro\Shared\Database;
use Planivro\Shared\Input;
use Planivro\Shared\Request;
use Planivro\Shared\Response;
use Planivro\Sync\RecordService;

final class OwnerRoutes implements Route
{
    public function __construct(
        private readonly Database $db,
        private readonly SessionService $sessions,
        private readonly OwnerService $owners,
        private readonly OwnerPolicy $policy,
        private readonly AuditLogger $audit,
        private readonly RecordService $records,
    ) {
    }

    public function handle(Request $request): ?Response
    {
        if (!str_starts_with($request->path, '/owner/')) {
            return null;
        }
        $actor = $this->sessions->authenticate($request->bearerToken());
        try {
            return $this->dispatch($request, $actor);
        } catch (ApiError $error) {
            $this->audit->record(
                $actor, null, 'owner.request', substr($request->path, 0, 255),
                $request->requestId, $error->status === 403 ? 'denied' : 'failed',
            );
            throw $error;
        }
    }

    private function dispatch(Request $request, Principal $actor): Response
    {
        $this->policy->requireOwner($actor);
        $body = $request->body;
        $route = $request->method . ' ' . $request->path;
        if ($route === 'GET /owner/users') {
            Input::only($request->query, ['limit', 'offset']);
            Input::only($body, []);
            return new Response($this->owners->listUsers(
                $actor, Input::page($request->query, 'limit', 50, 100),
                Input::page($request->query, 'offset', 0, 1000000), $request->requestId,
            ));
        }
        if ($route === 'GET /owner/audit') {
            Input::only($request->query, ['limit', 'after']);
            Input::only($body, []);
            return new Response($this->owners->listAudit(
                $actor, Input::page($request->query, 'limit', 50, 100),
                Input::page($request->query, 'after', 0, 1000000),
            ));
        }
        if ($route === 'PATCH /owner/registration') {
            Input::only($body, ['enabled']);
            if (!is_bool($body['enabled'] ?? null)) {
                throw new ApiError(422, 'invalid_input', 'enabled must be a boolean.');
            }
            return new Response($this->owners->setRegistration($actor, $body['enabled'], $request->requestId));
        }
        if (preg_match('#^/owner/users/([A-Za-z0-9_-]{1,80})(/(?:sessions|recovery))?$#D', $request->path, $match)) {
            if ($request->method === 'PATCH' && !isset($match[2])) {
                return new Response($this->owners->updateUser($actor, $match[1], $body, $request->requestId));
            }
            if ($request->method === 'DELETE' && ($match[2] ?? '') === '/sessions') {
                Input::only($body, []);
                return new Response($this->owners->revokeSessions($actor, $match[1], $request->requestId));
            }
            if ($request->method === 'POST' && ($match[2] ?? '') === '/recovery') {
                Input::only($body, []);
                return new Response($this->owners->initiateRecovery(
                    $actor, $match[1], $request->requestId, $request->ip,
                ), 202);
            }
        }
        if (preg_match('#^/owner/users/([A-Za-z0-9_-]{1,80})/content/(task|list|note|occurrence)(?:/([A-Za-z0-9_@.:-]{1,160}))?(?:/(history|restore))?$#D', $request->path, $match)) {
            return $this->content($request, $actor, $match);
        }
        throw new ApiError(404, 'not_found', 'Endpoint not found.');
    }

    private function content(Request $request, Principal $actor, array $match): Response
    {
        $target = $match[1];
        $kind = $match[2];
        $id = $match[3] ?? null;
        $action = $match[4] ?? '';
        return $this->db->transaction(function () use ($request, $actor, $target, $kind, $id, $action): Response {
            $this->policy->requireOwner($actor);
            if ($request->method === 'GET' && $action !== 'restore') {
                Input::only($request->body, []);
                Input::only($request->query, ['limit', 'offset']);
                $limit = Input::page($request->query, 'limit', 100, 100);
                $offset = Input::page($request->query, 'offset', 0, 1000000);
                $result = $id === null
                    ? $this->records->list($target, $kind, $limit, $offset)
                    : ($action === 'history'
                        ? $this->records->history($target, $kind, $id, $limit, $offset)
                        : ['record' => $this->records->get($target, $kind, $id)]);
                $event = 'content.read';
            } elseif ($request->method === 'POST' && $id !== null && $action === 'restore') {
                Input::only($request->body, ['historyRevision', 'expectedRevision', 'operationId']);
                $result = $this->records->restore(
                    $actor->userId, $target, $kind, $id,
                    Input::integer($request->body, 'historyRevision', 1, PHP_INT_MAX),
                    Input::integer($request->body, 'expectedRevision', 0, PHP_INT_MAX),
                    Input::text($request->body, 'operationId', 80),
                );
                $event = 'content.restore';
            } elseif ($request->method === 'POST' && $id === null && $action === '') {
                Input::only($request->body, ['operationId', 'entity', 'id', 'baseRevision', 'deleted', 'data']);
                if (($request->body['entity'] ?? null) !== $kind) {
                    throw new ApiError(422, 'invalid_input', 'Entity must match the content path.');
                }
                $result = $this->records->apply($actor->userId, $target, $request->body);
                $event = 'content.write';
            } else {
                throw new ApiError(404, 'not_found', 'Endpoint not found.');
            }
            $this->audit->record($actor, $target, $event, $request->path, $request->requestId);
            return new Response($result);
        });
    }
}
