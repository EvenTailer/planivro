<?php
declare(strict_types=1);

namespace Planivro\Auth;

final class ResetPasswordMessage
{
    public static function send(Mailer $mailer, string $email, string $link): void
    {
        $subject = 'Сброс пароля Planivro';
        $text = "Задайте новый пароль для входа в Planivro:\n$link\n\n"
            . "Ссылка действует один час и сработает только один раз.\n"
            . "Если вы не запрашивали сброс, просто проигнорируйте письмо.\n";
        $href = htmlspecialchars($link, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
        $html = <<<HTML
<!doctype html>
<html lang="ru">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>$subject</title>
</head>
<body style="margin:0;background:#f4f5f9;color:#1a2235;font-family:Arial,sans-serif">
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:#f4f5f9">
  <tr><td align="center" style="padding:24px 12px">
    <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:560px;background:#ffffff;border:1px solid #d9deea;border-radius:16px">
      <tr><td style="padding:28px 28px 24px;background:#283b88;color:#ffffff;border-radius:15px 15px 0 0">
        <table role="presentation" cellspacing="0" cellpadding="0">
          <tr>
            <td align="center" width="32" height="32" style="background:#ffffff;color:#283b88;border-radius:8px;font-size:18px;font-weight:bold">P</td>
            <td style="padding-left:12px;font-size:18px;font-weight:bold">Planivro</td>
          </tr>
        </table>
        <h1 style="margin:20px 0 0;font-size:28px;line-height:34px;font-weight:bold">Сброс пароля</h1>
      </td></tr>
      <tr><td style="padding:28px;font-size:16px;line-height:24px">
        <p style="margin:0 0 20px">Воспользуйтесь ссылкой, чтобы задать новый пароль для входа в Planivro.</p>
        <table role="presentation" cellspacing="0" cellpadding="0" style="margin:0 0 20px">
          <tr><td bgcolor="#3449a4" style="border-radius:8px">
            <a href="$href" style="display:inline-block;padding:12px 20px;color:#ffffff;text-decoration:none;font-weight:bold">Задать новый пароль</a>
          </td></tr>
        </table>
        <p style="margin:0 0 16px;color:#535d70">Ссылка действует один час и сработает только один раз.</p>
        <p style="margin:0;color:#535d70;font-size:14px;line-height:20px">Если вы не запрашивали сброс, просто проигнорируйте это письмо.</p>
      </td></tr>
    </table>
  </td></tr>
</table>
</body>
</html>
HTML;
        $mailer->send($email, $subject, $text, $html);
    }
}
