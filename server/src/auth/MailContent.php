<?php
declare(strict_types=1);

namespace Planivro\Auth;

final class MailContent
{
    /** @return array{array<string, string>, string} */
    public static function encode(string $text, ?string $html): array
    {
        $headers = ['MIME-Version' => '1.0'];
        if ($html === null) {
            return [$headers + [
                'Content-Type' => 'text/plain; charset=UTF-8',
                'Content-Transfer-Encoding' => 'base64',
            ], chunk_split(base64_encode($text))];
        }
        $boundary = 'planivro-' . bin2hex(random_bytes(16));
        $body = '';
        foreach (['plain' => $text, 'html' => $html] as $type => $content) {
            $body .= "--$boundary\r\nContent-Type: text/$type; charset=UTF-8\r\n"
                . "Content-Transfer-Encoding: base64\r\n\r\n" . chunk_split(base64_encode($content));
        }
        return [$headers + ['Content-Type' => 'multipart/alternative; boundary="' . $boundary . '"'],
            $body . "--$boundary--\r\n"];
    }

    public static function subject(string $subject): string
    {
        return substr(mb_encode_mimeheader('Subject: ' . $subject, 'UTF-8', 'B', "\r\n"), 9);
    }
}
