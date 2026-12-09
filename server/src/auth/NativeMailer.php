<?php
declare(strict_types=1);

namespace Planivro\Auth;

final class NativeMailer implements Mailer
{
    public function __construct(private readonly string $from) {}

    public function send(string $to, string $subject, string $text, ?string $html = null): void
    {
        if (filter_var($this->from, FILTER_VALIDATE_EMAIL) === false
            || strpbrk($this->from . $to . $subject, "\r\n") !== false) {
            throw new \RuntimeException('Mail transport is not configured');
        }
        [$headers, $body] = MailContent::encode($text, $html);
        if (!mail($to, MailContent::subject($subject), $body, ['From' => $this->from] + $headers)) {
            throw new \RuntimeException('Mail transport failed');
        }
    }
}
