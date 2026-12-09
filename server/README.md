# Planivro API

A modular PHP API for the Windows/Android application's accounts and personal
content. The native client now synchronizes authenticated account workspaces while
retaining SQLite for offline edits. The owner deployed this API to
`https://api.gramilya.xyz/v1`; registration/mail and physical-device checks remain
separate deployment tasks.

## Implemented boundaries

- [Account and owner endpoints](../docs/api/auth-v1.md): registration always creates `user`; email verification and password recovery
  use expiring, single-use token hashes. Email normalization trims and lowercases
  the entire ASCII address; the database enforces uniqueness. No dot/plus alias
  rewriting is performed.
- Argon2id passwords, opaque access/refresh credentials, per-device revocation,
  refresh rotation with durable replay-family revocation, account/IP throttling.
- Hosting-controlled first-owner provisioning, TOTP MFA, recent reauthentication,
  live permission checks, last-active-owner protection, account blocking/roles,
  recovery initiation and an application-readable, append-only audit trail.
- Account-scoped tasks, lists, rich-text notes and recurrence exceptions; atomic
  revisions, history, relationship cleanup, tombstones and operation idempotency.
  Conflicts preserve both the submitted and current version rather than silently
  overwriting text. See [sync protocol](../docs/api/sync-v1.md).
- Explicit owner target-account content access and restoration, audited together
  with successful writes. Owner changes enter the target account's feed.
- An encrypted durable mail queue; retries do not depend on the HTTP request
  successfully contacting a mail server. Sent queue payloads are erased. Delivery
  is at least once if SMTP succeeds before a later database commit fails.

Only `public/` is web-accessible. Bootstrap, configuration, migrations, tests and
CLI commands must remain outside the public document root.

## Requirements and local development

The source targets PHP 8.2+ and MySQL 8.0+/MariaDB 10.6+ with InnoDB. Use a
currently supported, patched PHP branch for deployment; PHP 8.4 is the local test
runtime. PHP 8.2 security support ends on 31 December 2026 according to
[PHP's support schedule](https://www.php.net/supported-versions.php).

Required PHP capabilities: `pdo_mysql`, `mbstring`, `openssl`, `json`, and
`password_hash(..., PASSWORD_ARGON2ID)`. Production hashing defaults to 64 MiB,
three iterations and one thread; benchmark this on the actual hosting resource
limit before opening registration. There are no third-party PHP packages to
install. API protocol, SQL migration and Flutter database versions are separate.

1. Copy `config/example.php` to `config/local.php`; it is ignored by Git. Fill in
   database credentials and a separate random application key. Environment
   variables with the same names override the file. Generate the key privately
   with `php bin/console.php key:generate`; do not paste it into commits or logs.
2. Use a dedicated database/user. Run `php bin/console.php migrate` using a
   migration-capable database identity. Runtime permissions need ordinary DML;
   tests additionally need a dedicated disposable schema and trigger permissions.
3. Set `PLANIVRO_ENV=local` only for loopback development. Run from `server/`:
   `php -S 127.0.0.1:18765 -t public public/index.php`. Production requires HTTPS;
   forwarded headers are not accepted as proof of TLS or caller IP.
4. `GET /v1/health` checks successful API composition. JSON requests use
   `Content-Type: application/json`; authenticated calls use `Authorization: Bearer`.
   Limits include 2 MiB per HTTP request and bounded content pages.

On this computer the portable tools are under
`D:\program\progrmming\tools\php-8.4.28` and
`D:\program\progrmming\tools\mariadb-11.4.14-winx64`. The isolated local test
database uses loopback port 33316. No system service or global PATH change is
required. These are machine-local setup details, not application configuration.

## Owner bootstrap and registration gates

Run `owner:bootstrap` from the private hosting CLI with
`PLANIVRO_OWNER_EMAIL` and `PLANIVRO_OWNER_PASSWORD` in that process's environment.
It refuses to create another initial owner. Secrets must not be command arguments.
To add another owner without replacing existing accounts, use the private CLI
`owner:create` with the same environment variables. It rejects existing emails,
records `owner.hosting_create`, and follows the configured MFA policy. No public
registration route can choose the owner role. Passwords contain 8–128 characters.
Owner MFA is optional by default (`PLANIVRO_OWNER_MFA_REQUIRED=0`): an owner without
configured MFA can sign in, open content and administer accounts using a password.
Set the hosting flag to `1` to require enrollment before access. Existing owners
with confirmed MFA still need their TOTP code in either mode; this flag never
clears an enrolled secret. Enrollment uses `/auth/mfa/setup` with the password and
`/auth/mfa/confirm` with a code. Used TOTP counters cannot be replayed.

Public registration is closed by default. It requires **all** of these:

- deployment flag `PLANIVRO_REGISTRATION_ENABLED=1`;
- verified mail setup explicitly recorded as `PLANIVRO_MAIL_DELIVERY_VERIFIED=1`;
- an active owner (with confirmed MFA when the hosting policy requires it);
- registration enabled in database settings by an authenticated owner endpoint.

For authenticated SMTP, enable PHP cURL with SMTPS support and set
`PLANIVRO_SMTP_HOST` to the provider's submission hostname (implicit TLS on port
465). Set `PLANIVRO_MAIL_FROM` to the full mailbox address and
`PLANIVRO_SMTP_PASSWORD` to its password in the private configuration or process
environment. The mailbox address is also the SMTP login and envelope sender.
With both SMTP settings empty, the worker uses PHP's native mail transport.
For Hoster Mail, the provider documents `smtp.hoster.by` on port 465.
See [Hoster Mail client settings](https://hoster.by/help/hoster-mail/kak-podklyuchit-populyarnye-pochtovye-klienty-k-pochtovomu-serveru/).

Run `php bin/console.php mail:test <email>` from the hosting CLI to check SMTP
before opening recovery. Then run `php bin/console.php mail:work` from hosting
CRON, normally once per minute. Verify delivery, mail authentication, and the
worker on the hosting account before setting `PLANIVRO_MAIL_DELIVERY_VERIFIED=1`.
For recovery only, keep `PLANIVRO_REGISTRATION_ENABLED=0`. Development tests use an
in-memory mail transport and send no email. Point `PLANIVRO_APP_URL` at the
API site's HTTPS origin for browser recovery. Reset emails open `/reset-password`;
older links at the root still work. Tokens stay in URL fragments until the form
posts them to the API. The native forms also accept pasted links.

Owner actions require password reauthentication within the preceding five
minutes, plus TOTP when MFA is configured or required. Owners can reset/revoke access, never retrieve existing passwords or
credentials. The CLI `owner:recover --confirm` requires hosting control, revokes
sessions/action tokens, resets MFA and records recovery evidence. It can also set
a new password from `PLANIVRO_OWNER_PASSWORD`. Back up first; enroll MFA again if required by the hosting policy.
Do not expose this command through an HTTP route.

## Hosting deployment

The existing host supports PHP/MySQL according to the supplied control-panel
screenshots. Its current PHP/extensions, database version, mail delivery, CRON,
TLS handling and document-root options still need practical verification.

Expose only `server/public` through the hosting document root or an equivalent
server mapping; do not upload the whole repository into an unrestricted website
directory. Apache can use the included `.htaccess`; verify that rewrite and
Authorization forwarding actually work on the host. Other servers need equivalent
routing to `public/index.php`. No new domain or VPS is required by this design,
but an existing site's routing must be configured correctly.

The default protocol prefix is `/v1`; `PLANIVRO_API_BASE_PATH` can set `/api/v1`
when integrating an existing site's protected API mount. The public mount must
still leave private directories outside web access. If the hosting panel cannot
provide that separation, resolve its deployment layout before publishing files.
Reverse-proxy TLS termination needs an explicitly verified server configuration;
do not enable local HTTP mode for a public proxy.

Keep the application key with protected backups. It encrypts pending mail/MFA
secrets and signs cursors. Losing it requires controlled owner recovery, mail-token
replacement and client cursor reconciliation; it is not interchangeable with a
new randomly generated key on each request.

## Verification

Use a disposable schema whose name starts with `planivro_test`. The runner refuses
other database names and deletes test-table contents before every scenario.

```powershell
$env:PLANIVRO_TEST_DB_DSN = 'mysql:host=127.0.0.1;port=33316;dbname=planivro_test;charset=utf8mb4'
$env:PLANIVRO_TEST_DB_USER = 'test_user'
# Set PLANIVRO_TEST_DB_PASSWORD privately in this process.
php server/tests/run.php
```

Run PHP lint on all handwritten PHP files, then the integration runner and
`scripts/check-source-size.ps1`. Checks use real SQL transactions and injected
storage/mail failures, not SQLite substitutes. Final verified counts and limits
are recorded in [the audit report](../docs/reviews/solid-audit-2026-12-06.md).

## Remaining product work

Flutter authentication, isolated account switching and content sync connect to
the API. SQLite schema 3 migrates account outboxes and tracks server revisions
separately; immutable leased operations support retry and conflict resolution.
Anonymous local-review data is not automatically enrolled into an account.
Physical Android testing and controlled reconciliation after server backup
restoration remain outstanding.

Full-system backup/restore with sync-generation reconciliation, automated retention,
system notifications and signed internet-delivered updates are not implemented.
Record history is not a substitute for tested encrypted system backups. No history,
tombstones or operation receipts are automatically pruned in this increment;
monitor growth against the hosting disk quota and define a reconciliation policy
before adding retention. Hosting deployment, actual email delivery, Oracle MySQL
and Android-device networking require checks in their real environments.
