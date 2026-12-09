<?php
declare(strict_types=1);

$nonce = base64_encode(random_bytes(18));
$resetEndpoint = htmlspecialchars($basePath . '/auth/reset-password', ENT_QUOTES, 'UTF-8');
header('Content-Type: text/html; charset=UTF-8');
header('Cache-Control: no-store');
header('Referrer-Policy: no-referrer');
header('X-Content-Type-Options: nosniff');
header('X-Robots-Tag: noindex, nofollow');
header("Content-Security-Policy: default-src 'none'; script-src 'nonce-$nonce'; "
    . "style-src 'nonce-$nonce'; connect-src 'self'; form-action 'none'; base-uri 'none'; frame-ancestors 'none'");
?>
<!doctype html>
<html lang="ru">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Новый пароль — Planivro</title>
<style nonce="<?= $nonce ?>">
  :root {
    color-scheme: light;
    --page: #f4f5f9;
    --surface: #fff;
    --ink: #1a2235;
    --muted: #535d70;
    --line: #d9deea;
    --accent: #3449a4;
    --error: #a42432;
    font: 1rem / 1.55 system-ui, sans-serif;
  }
  @media (prefers-color-scheme: dark) {
    :root {
      color-scheme: dark;
      --page: #171a24;
      --surface: #202432;
      --ink: #f0f2fb;
      --muted: #b9c0d2;
      --line: #444c61;
      --accent: #becaff;
      --error: #ffb1bb;
    }
  }
  * { box-sizing: border-box; }
  [hidden] { display: none !important; }
  body { margin: 0; background: var(--page); color: var(--ink); padding: 32px 16px; }
  main {
    max-width: 480px;
    margin: clamp(0px, 8vh, 80px) auto 0;
    padding: clamp(24px, 6vw, 40px);
    background: var(--surface);
    border: 1px solid var(--line);
    border-radius: 16px;
  }
  .brand { margin: 0 0 24px; display: flex; align-items: center; gap: 12px; font-weight: 650; }
  .mark {
    width: 32px;
    height: 32px;
    display: grid;
    place-items: center;
    border-radius: 8px;
    background: var(--accent);
    color: var(--surface);
  }
  h1 { margin: 0 0 8px; font-size: clamp(1.5rem, 5vw, 2rem); line-height: 1.2; font-weight: 650; }
  p { margin: 0; color: var(--muted); }
  form { margin-top: 24px; display: grid; gap: 16px; }
  label { display: grid; gap: 4px; font-weight: 600; }
  input, button { min-height: 48px; font: inherit; border-radius: 8px; padding: 8px 12px; }
  input { width: 100%; border: 1px solid var(--line); background: var(--surface); color: var(--ink); }
  button { border: 0; background: var(--accent); color: var(--surface); cursor: pointer; font-weight: 650; }
  button:disabled { opacity: .62; cursor: wait; }
  :focus-visible { outline: 2px solid var(--accent); outline-offset: 3px; }
  #error { color: var(--error); }
</style>
<main data-endpoint="<?= $resetEndpoint ?>">
  <p class="brand"><span class="mark" aria-hidden="true">P</span>Planivro</p>
  <h1>Новый пароль</h1>
  <p id="status" role="status" tabindex="-1">Откройте ссылку из письма для сброса пароля Planivro.</p>
  <form method="post" hidden>
    <label>Новый пароль
      <input id="password" type="password" autocomplete="new-password" aria-describedby="hint" required>
    </label>
    <p id="hint">От 8 до 128 символов</p>
    <label>Повторите новый пароль
      <input id="confirmation" type="password" autocomplete="new-password" required>
    </label>
    <p id="error" role="alert" hidden></p>
    <button type="submit">Сохранить новый пароль</button>
  </form>
</main>
<script nonce="<?= $nonce ?>">
  (() => {
    let token = new URLSearchParams(location.hash.slice(1)).get("reset") ?? "";
    if (!/^[A-Za-z0-9_-]{43}$/.test(token)) return;

    history.replaceState(null, "", location.pathname);
    const main = document.querySelector("main");
    const status = document.querySelector("#status");
    const form = document.querySelector("form");
    const password = document.querySelector("#password");
    const confirmation = document.querySelector("#confirmation");
    const error = document.querySelector("#error");
    const button = form.querySelector("button");
    const expired = "Ссылка уже использована или истекла. Запросите новое письмо в Planivro.";
    const unavailable = "Не удалось сохранить пароль. Попробуйте ещё раз.";
    const showError = (message) => {
      error.textContent = message;
      error.hidden = false;
    };
    form.hidden = false;
    status.textContent = "Задайте новый пароль для входа в Planivro.";

    form.addEventListener("submit", async (event) => {
      event.preventDefault();
      if (button.disabled) return;
      error.hidden = true;
      const nextPassword = password.value;
      const length = Array.from(nextPassword).length;
      if (length < 8 || length > 128) {
        showError("Пароль должен содержать от 8 до 128 символов.");
        password.focus();
        return;
      }
      if (nextPassword !== confirmation.value) {
        showError("Пароли не совпадают.");
        confirmation.focus();
        return;
      }
      button.disabled = true;
      button.textContent = "Сохраняем…";
      try {
        const response = await fetch(main.dataset.endpoint, {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          credentials: "omit",
          redirect: "error",
          body: JSON.stringify({ token, password: nextPassword }),
        });
        const result = await response.json();
        if (response.ok && result.reset === true) {
          token = "";
          form.reset();
          form.hidden = true;
          status.textContent = "Пароль сохранён. Откройте Planivro и войдите с новым паролем.";
          status.focus();
        } else if (result.error?.code === "invalid_token") {
          token = "";
          form.reset();
          form.hidden = true;
          status.textContent = expired;
          status.focus();
        } else if (response.status === 429) {
          showError("Слишком много попыток. Подождите и повторите.");
        } else {
          showError(unavailable);
        }
      } catch {
        showError(unavailable);
      } finally {
        button.disabled = false;
        button.textContent = "Сохранить новый пароль";
      }
    });
  })();
</script>
</html>
