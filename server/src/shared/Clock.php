<?php
declare(strict_types=1);

namespace Planivro\Shared;

interface Clock
{
    public function now(): int;
}
