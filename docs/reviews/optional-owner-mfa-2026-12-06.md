# Password-only owner access — 2026-12-06

The product owner explicitly requested proceeding without mandatory two-step authentication. `PLANIVRO_OWNER_MFA_REQUIRED` defaults to `0`; set it to `1` at the hosting composition boundary to restore mandatory enrollment. This is a server policy, never a client role flag or fake MFA timestamp.

Unenrolled owners can log in, refresh sessions, open their workspace and use owner routes with a password. Login and `/auth/me` return `requiresMfaEnrollment=false`, allowing both new and previously cached enrollment sessions to settle correctly. Sensitive owner actions still require recent password confirmation. Live account role/status, session validity, token rotation/replay protection, last-owner protection, audit logging, throttling and account isolation remain enforced. Registration retains deployment/mail/explicit-enabled gates and uses the configured owner-MFA policy.

An owner who previously confirmed MFA still needs a valid authenticator code, even when mandatory enrollment is off. No existing MFA secrets were erased. The requested local owner had no enrolled MFA. Its real HTTP password-only login, `/auth/me`, owner user-list access and password-only reauthentication succeeded; the verification session was logged out. No credentials or tokens were written to tracked files.

The native administrative confirmation dialog now requires only the password. The optional authenticator field is collapsed and used for already-protected accounts. Its old unconditional code validation was removed; server authorization remains authoritative.

## Verification

- 52/52 server tests passed in the dedicated disposable test database, covering both policy modes, existing configured MFA, password-only login/profile/content/owner access/reauthentication/refresh, denial to ordinary or blocked users and invalidated old tokens.
- 20 focused Flutter tests passed, including password-only confirmation and clearing a cached mandatory-enrollment state after profile refresh. Analysis reported no issues; formatting, source-size and diff checks passed.
- Windows Release `i-review` built successfully and was opened. The window reports Planivro and responds. The generated build configuration was restored to `PLANIVRO_LOCAL_REVIEW=false`; ordinary release authorization is unchanged. This separate review artifact also includes the previously prepared eight-character registration/reset policy.

Actual owner authentication was verified over the running local HTTP API; the user's native authentication screens were not automated. No ordinary release/Android package or hosting deployment was produced. Existing anonymous local task/note data remains separate from the owner's account namespace; enrollment/synchronization is still pending.
