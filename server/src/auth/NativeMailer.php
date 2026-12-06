<?php
declare(strict_types=1);

namespace Planivro\Auth;

final class NativeMailer implements Mailer
{
    public function __construct(private readonly string $from) {}

    public function send(string $to, string $subject, string $text): void
    {
        if (filter_var($this->from, FILTER_VALIDATE_EMAIL) === false
            || strpbrk($this->from . $to . $subject, "\r\n") !== false) {
            throw new \RuntimeException('Mail transport is not configured');
        }
        if (!mail($to, $subject, $text, [
            'From' => $this->from,
            'Content-Type' => 'text/plain; charset=UTF-8',
        ])) {
            throw new \RuntimeException('Mail transport failed');
        }
    }
}
