# Local API and native account testing

This workflow runs entirely on the Windows development computer. It does not
upload the API or data to the hosting account. The existing local SQLite workspace
is preserved, and the API uses a separate persistent development database.

## Start and stop

From the repository root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/start-local-server.ps1
```

The process-only execution-policy setting does not change Windows policy. Services
run in hidden processes, with no system service installation or startup task:

| Service | Address |
| --- | --- |
| PHP API | `http://127.0.0.1:18765/v1` |
| Captured verification/reset mail | `http://127.0.0.1:8025` |
| Local SMTP capture | `127.0.0.1:1025` |
| Development MariaDB | `127.0.0.1:33317`, database `planivro_development` |

Mailpit does not forward mail externally. Registration and password recovery use
the actual encrypted queue and mail worker, then local SMTP capture. Open the
captured message and paste its verification/reset link into the account form.

The separate automated-test database remains on port 33316 with a name beginning
`planivro_test`; test resets never touch the development database.

To stop the local stack without deleting data:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/stop-local-server.ps1
```

The stop script verifies recorded process paths and command markers, then shuts
down MariaDB cleanly. Occupied unrelated ports/processes are preserved.

## Tools and private configuration

Tools remain on D:, under `D:\program\progrmming\tools`: PHP 8.4.28,
MariaDB 11.4.14 and Mailpit 1.34.1. The official Mailpit archive was checked against
the SHA-256 published with its GitHub release. Windows secure storage additionally
requires C++ ATL, installed in the existing Build Tools on D: without rebooting.

Private runtime files are under
`D:\program\progrmming\cache\planivro-development`. They include the stable
application key, database password, development accounts, MFA bootstrap material,
database files, captured mail and process logs. `server/config/local.php` is an
ignored pointer to that private configuration. An existing different private
configuration is never overwritten automatically.

`LOCAL-TEST-ACCOUNTS.txt` in the runtime directory contains two ordinary, verified
test logins. These are real accounts in the local database, not a mock user selector.
`local-accounts.json` additionally contains the local owner's password and TOTP
secret for explicit owner/MFA checks. Never publish these files or reuse the test
credentials on a public deployment.

Local provisioning is a private CLI operation guarded by `PHP_SAPI=cli`, local
environment and the exact loopback development DSN. It provisions the owner through
the normal owner/session/MFA services, enables the development registration setting
and creates the two test accounts. Public registration still creates only `user`.
Repeat setup preserves keys, credentials and existing content.

## Windows app

```powershell
Set-Location app
flutter run -d windows --dart-define=PLANIVRO_DEVELOPER_TOOLS=true --dart-define=PLANIVRO_API_URL=http://127.0.0.1:18765/v1
```

User builds pin `https://api.gramilya.xyz/v1` and hide connection settings. Only an
explicit developer debug build accepts an alternate endpoint. HTTPS is required
for remote addresses; plaintext HTTP is restricted to loopback development.

Use Profile to sign in/register, verify a message, recover access, inspect/revoke
device sessions, sign out or switch accounts. Tokens use platform-secure storage,
not ordinary preferences. The Windows plugin encrypts its files with AES-GCM and
stores the encryption key in Windows Credential Manager. Android uses its native
secure cipher/Keystore implementation, with application backup disabled.

Settings provides persistent light/dark/system appearance and account access.
After owner sign-in, Management opens users and audit events. Local owner login
and authenticator setup instructions are in `LOCAL-OWNER-ACCOUNT.txt` beside the
private development configuration. This file contains development credentials;
it stays outside the repository. Owner access still requires password and MFA.

Local database IDs are UUID namespaces derived from server URL plus server account
ID. They are intentionally distinct from server user IDs. Each account gets its
own SQLite file, drafts and outbox; signing out preserves pending work. Original
guest data stays in its original local workspace and is not assigned to a login.
Server permissions always come from the authenticated API, never cached role flags.

This increment connects account authentication, not client content synchronization.
Task/note data is still stored on the device. Do not upload the legacy outbox as
server revision data; enrollment, sync leasing, revisions and conflict UI remain
separate integration work.

The loopback API is reachable on this PC only. Physical-tablet testing needs a
separate local-network HTTPS/tunnel setup; `127.0.0.1` on a tablet refers to the
tablet itself. No TLS bypass or public firewall exposure is configured here.

## Verification

The normal Flutter test suite uses isolated databases and fake credential vaults.
An opt-in live integration test uses the real native HTTP client and local API:

```powershell
$env:PLANIVRO_LIVE_ACCOUNTS_FILE = 'D:\program\progrmming\cache\planivro-development\local-accounts.json'
flutter test --no-pub test/local_account_integration_test.dart
```

This verifies real logins/logout/session revocation and separated account SQLite
content. It does not substitute for native secure-storage plugin or tablet checks.
Rendered review artifacts use the real Flutter widgets, system fonts and isolated
fixture data. They do not populate or change the owner's actual workspace.
