<?php
declare(strict_types=1);

require dirname(__DIR__) . '/bootstrap.php';

use Planivro\Http\ApplicationFactory;
use Planivro\Shared\ApiError;
use Planivro\Shared\Request;
use Planivro\Shared\Response;
use Planivro\Shared\ServerConfig;
use Planivro\Shared\SystemClock;

try {
    $config = ServerConfig::load();
    $request = Request::fromGlobals($config->text('PLANIVRO_ENV') === 'local');
    $basePath = $config->text('PLANIVRO_API_BASE_PATH', '/v1');
    if ($request->method === 'GET' && in_array($request->path, ['/', '/reset-password'], true)) {
        require dirname(__DIR__) . '/src/http/password_reset_page.php';
        exit;
    }
    $api = ApplicationFactory::create(
        $config->connect(), new SystemClock(), ApplicationFactory::authConfig($config),
        $basePath,
    );
    $response = $api->handle($request);
} catch (ApiError $error) {
    $response = new Response(['error' => [
        'code' => $error->errorCode, 'message' => $error->getMessage(),
    ]], $error->status);
} catch (Throwable $error) {
    error_log('Planivro startup ' . get_class($error));
    $response = new Response(['error' => [
        'code' => 'service_unavailable', 'message' => 'Service is temporarily unavailable.',
    ]], 503);
}
$response->emit();
