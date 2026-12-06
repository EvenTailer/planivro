<?php
declare(strict_types=1);

namespace Planivro\Http;

use Planivro\Auth\AccountService;
use Planivro\Auth\MfaService;
use Planivro\Auth\SessionService;
use Planivro\Shared\Input;
use Planivro\Shared\Request;
use Planivro\Shared\Response;

final class AuthRoutes implements Route
{
    public function __construct(
        private readonly AccountService $accounts,
        private readonly SessionService $sessions,
        private readonly MfaService $mfa,
    ) {
    }

    public function handle(Request $request): ?Response
    {
        $route = $request->method . ' ' . $request->path;
        $body = $request->body;
        switch ($route) {
            case 'POST /auth/register':
                return new Response($this->accounts->register($body, $request->ip), 202);
            case 'POST /auth/verify':
                Input::only($body, ['token']);
                return new Response($this->accounts->verify(Input::text($body, 'token', 128)));
            case 'POST /auth/forgot-password':
                Input::only($body, ['email']);
                return new Response($this->accounts->forgotPassword(
                    Input::text($body, 'email', 254), $request->ip,
                ), 202);
            case 'POST /auth/reset-password':
                Input::only($body, ['token', 'password']);
                return new Response($this->accounts->resetPassword(
                    Input::text($body, 'token', 128),
                    Input::text($body, 'password'),
                    $request->ip,
                ));
            case 'POST /auth/login':
                Input::only($body, ['email', 'password', 'deviceName', 'totp']);
                return new Response($this->sessions->login(
                    Input::text($body, 'email', 254),
                    Input::text($body, 'password'),
                    Input::text($body, 'deviceName', 480),
                    $request->ip,
                    isset($body['totp']) ? Input::text($body, 'totp', 6) : null,
                ));
            case 'POST /auth/refresh':
                Input::only($body, ['refreshToken']);
                return new Response($this->sessions->refresh(
                    Input::text($body, 'refreshToken', 128), $request->ip,
                ));
            case 'GET /auth/me':
                Input::only($body, []);
                return new Response(['user' => $this->sessions->authenticate(
                    $request->bearerToken(), true,
                )->toArray()]);
            case 'PATCH /auth/profile':
                return new Response($this->accounts->updateProfile(
                    $this->sessions->authenticate($request->bearerToken()), $body,
                ));
            case 'POST /auth/logout':
                Input::only($body, []);
                $this->sessions->logout($this->sessions->authenticate($request->bearerToken(), true));
                return new Response(['loggedOut' => true]);
            case 'POST /auth/reauthenticate':
                Input::only($body, ['password', 'totp']);
                return new Response($this->sessions->reauthenticate(
                    $this->sessions->authenticate($request->bearerToken()),
                    Input::text($body, 'password'),
                    isset($body['totp']) ? Input::text($body, 'totp', 6) : null,
                ));
            case 'POST /auth/mfa/setup':
                Input::only($body, ['password']);
                return new Response($this->mfa->setup(
                    $this->sessions->authenticate($request->bearerToken(), true),
                    Input::text($body, 'password'),
                ));
            case 'POST /auth/mfa/confirm':
                Input::only($body, ['code']);
                return new Response($this->mfa->confirm(
                    $this->sessions->authenticate($request->bearerToken(), true),
                    Input::text($body, 'code', 6),
                ));
            case 'GET /auth/sessions':
                Input::only($body, []);
                return new Response(['sessions' => $this->sessions->listSessions(
                    $this->sessions->authenticate($request->bearerToken()),
                )]);
        }
        if ($request->method === 'DELETE'
            && preg_match('#^/auth/sessions/([A-Za-z0-9_-]{1,80})$#D', $request->path, $match)) {
            Input::only($body, []);
            $this->sessions->revokeSession(
                $this->sessions->authenticate($request->bearerToken()), $match[1],
            );
            return new Response(['revoked' => true]);
        }
        return null;
    }
}
