<?php
declare(strict_types=1);

namespace Planivro\Http;

use Planivro\Shared\Request;
use Planivro\Shared\Response;

interface Route
{
    public function handle(Request $request): ?Response;
}
