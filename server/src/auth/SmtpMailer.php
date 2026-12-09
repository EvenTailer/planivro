<?php
declare(strict_types=1);

namespace Planivro\Auth;

final class SmtpMailer implements Mailer
{
    public function __construct(
        private readonly string $host,
        private readonly string $from,
        #[\SensitiveParameter] private readonly string $password,
    ) {
        if (filter_var($host, FILTER_VALIDATE_DOMAIN, FILTER_FLAG_HOSTNAME) === false
            || filter_var($from, FILTER_VALIDATE_EMAIL) === false || $password === '') {
            throw new \RuntimeException('SMTP transport is not configured');
        }
        if (!extension_loaded('curl') || !in_array('smtps', curl_version()['protocols'], true)) {
            throw new \RuntimeException('PHP cURL with SMTPS support is required');
        }
    }

    public function send(string $to, string $subject, string $text, ?string $html = null): void
    {
        if (filter_var($to, FILTER_VALIDATE_EMAIL) === false || strpbrk($subject, "\r\n") !== false) {
            throw new \InvalidArgumentException('Invalid mail headers');
        }

        $domain = substr(strrchr($this->from, '@'), 1);
        $headers = [
            'From: ' . $this->from,
            'To: ' . $to,
            'Date: ' . gmdate('D, d M Y H:i:s +0000'),
            'Message-ID: <' . bin2hex(random_bytes(16)) . '@' . $domain . '>',
            'Subject: ' . MailContent::subject($subject),
        ];
        [$contentHeaders, $body] = MailContent::encode($text, $html);
        foreach ($contentHeaders as $name => $value) {
            $headers[] = "$name: $value";
        }
        $payload = implode("\r\n", $headers) . "\r\n\r\n" . $body;
        $offset = 0;
        $curl = curl_init('smtps://' . $this->host . ':465');
        if ($curl === false || !curl_setopt_array($curl, [
            CURLOPT_USERNAME => $this->from,
            CURLOPT_PASSWORD => $this->password,
            CURLOPT_MAIL_FROM => $this->from,
            CURLOPT_MAIL_RCPT => [$to],
            CURLOPT_UPLOAD => true,
            CURLOPT_READFUNCTION => static function ($handle, $stream, int $length) use ($payload, &$offset): string {
                $chunk = substr($payload, $offset, $length);
                $offset += strlen($chunk);
                return $chunk;
            },
            CURLOPT_CONNECTTIMEOUT => 5,
            CURLOPT_TIMEOUT => 15,
            CURLOPT_RETURNTRANSFER => true,
        ]) || curl_exec($curl) === false || curl_getinfo($curl, CURLINFO_RESPONSE_CODE) !== 250) {
            throw new \RuntimeException('SMTP delivery failed');
        }
    }
}
