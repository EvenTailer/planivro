<?php
declare(strict_types=1);

namespace Planivro\Auth;

interface Mailer
{
    public function send(string $to, string $subject, string $text, ?string $html = null): void;
}
