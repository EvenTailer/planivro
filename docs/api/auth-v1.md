# Account and owner API v1

Paths are relative to `/v1` or the configured API base. Send JSON objects with
`Content-Type: application/json`. Private routes require `Authorization: Bearer
<accessToken>`. TLS is mandatory outside explicit loopback development mode.

## Accounts and devices

| Method/path | JSON input / result |
| --- | --- |
| POST `/auth/register` | `email`, `password`, `displayName`; native registration requires the name. Older clients may omit it. Generic 202; verification mail queued when applicable. Deployment/owner gates apply; privilege fields are rejected. |
| POST `/auth/verify` | `token`; confirms email once. |
| POST `/auth/login` | `email`, `password`, `deviceName`, optional `totp`; returns credentials, session ID, expiry, safe user fields and MFA-enrollment state. |
| POST `/auth/refresh` | `refreshToken`; rotates credentials and consumes the old refresh token. |
| GET `/auth/me` | Current ID/email/role, nullable `displayName` and MFA-enrollment state. |
| PATCH `/auth/profile` | Authenticated own `displayName`; returns the canonical saved name. Caller identity comes from the session; ID/email/role fields are rejected. |
| POST `/auth/logout` | Revokes this session. |
| GET `/auth/sessions` | Own device metadata without credential hashes. |
| DELETE `/auth/sessions/{id}` | Revokes an own session; other accounts are inaccessible. |
| POST `/auth/forgot-password` | `email`; generic 202 for known/unknown addresses. Mail must be configured. |
| POST `/auth/reset-password` | `token`, `password`; resets password, confirms email possession, revokes sessions/action tokens; does not sign in. |
| POST `/auth/reauthenticate` | `password`, optional `totp`; updates this session's recent-authentication time. An enrolled owner also supplies TOTP; otherwise a password is sufficient when MFA is optional. |
| POST `/auth/mfa/setup` | `password`; initial owner enrollment secret/authenticator URI. Never log this response. |
| POST `/auth/mfa/confirm` | Six-digit `code`; confirms owner MFA and upgrades the enrollment session. |

Email is ASCII, trimmed and lowercased as a whole, with a unique database index.
Passwords contain 8–128 UTF-8 characters and at most 1024 bytes. They use Argon2id.
Display names are trimmed, nonempty, at most 60 Unicode code points, and contain no
control/format characters. Names need not be unique and are not login identifiers.
Existing accounts keep a null name until edited; the native client displays the
email's local part as fallback. Login and refresh return the current profile name.
Login errors do not distinguish missing/blocked/unverified accounts or incorrect
passwords. Unknown accounts still perform verification at the configured cost.
Account/IP throttles survive failed login transactions.

Default access lifetime is 15 minutes; refresh-family lifetime is 30 days from
login, not sliding. Session/token tables retain hashes. Rotation immediately
invalidates old access credentials. Replaying a consumed refresh token commits
revocation of that device family before returning an error; other devices remain
independent. Native auth must serialize refresh attempts. A lost refresh response
may require signing in again; preserve unsent local work instead of reusing an old
refresh token. Offline workspace access is not fresh server authentication.

Verification tokens expire after 24 hours; reset tokens after one hour. They are
random, single-use and stored as hashes. Pending mail is encrypted in a durable
queue; sent payloads are erased. Responses never return action tokens. Real mail
delivery and the native token/link handler remain to be verified/implemented.

First-owner provisioning, additional-owner creation (`owner:create`) and recovery
are private hosting CLI operations. `PLANIVRO_OWNER_MFA_REQUIRED` defaults to `0`: owners
without configured MFA can use password-only sessions. When set to `1`, an owner
awaiting enrollment is restricted to account/enrollment routes. Once MFA is
configured, owner login requires TOTP in either policy; accepted counters cannot
be replayed. There is no ordinary HTTP route to bypass or clear confirmed MFA.

## Owner administration

Every route rechecks live role/status/session and reauthentication within five
minutes. MFA is checked when configured for that owner or required by hosting policy. The target account is separate from the authenticated actor.

| Method/path | Input / effect |
| --- | --- |
| GET `/owner/users?limit=50&offset=0` | Paginated safe account metadata; audited. |
| PATCH `/owner/users/{id}` | `role: user\|owner` and/or `status: active\|blocked`; revokes sessions on change, audits atomically, protects the last active owner. |
| DELETE `/owner/users/{id}/sessions` | Revokes target sessions and audits. |
| POST `/owner/users/{id}/recovery` | Queues recovery to the registered email; audits the initiating owner. No reset credential returned. |
| PATCH `/owner/registration` | Boolean `enabled`; deployment/mail/owner-policy gates still apply. |
| GET `/owner/audit?limit=50&after=0` | Read-only events; no edit/delete route. |
| GET `/owner/users/{id}/content/{kind}` | Target content page, bounded by count/bytes; audited. |
| GET `/owner/users/{id}/content/{kind}/{record}` | Target record, including tombstones. |
| GET `/owner/users/{id}/content/{kind}/{record}/history` | Paginated revision metadata. |
| POST `/owner/users/{id}/content/{kind}` | One normal sync operation with expected base revision; audited with mutation. |
| POST `/owner/users/{id}/content/{kind}/{record}/restore` | `operationId`, `historyRevision`, `expectedRevision`; normal conflict checks and target feed. |

Kinds are `task`, `list`, `note`, `occurrence`. Personal reads/history/restore use
`/content/{kind}/...` and derive scope exclusively from the session. Owner writes
retain target ownership and enter the target's feed, not the owner's personal feed.
Owners may manage blocked targets; blocked targets cannot authenticate or sync.

Error shape is `{ "error": { "code", "message", "requestId" } }`, optionally with
safe details. Validation uses 422, invalid credentials 401, permission denial 403,
missing records 404, conflicting operation identity 409, throttling 429 and
transient storage failure 503. Stale revisions produce durable conflict results
as specified in [the sync contract](sync-v1.md).

No route exposes passwords, credential hashes, MFA ciphertext or encryption keys.
Audit records contain actor/target/resource/outcome/request ID, not note bodies
or secrets. Record restoration and account recovery do not implement system backup
restoration. See [deployment and remaining product work](../../server/README.md).
