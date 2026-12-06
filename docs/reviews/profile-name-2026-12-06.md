# Named account profiles — 2026-12-06

Registration now asks for a name or nickname. Email remains the login identifier;
display names are not unique usernames. Existing accounts display the email's
local part until the owner chooses a name. Account IDs and workspace namespaces
do not change.

The additive, retry-safe MySQL/MariaDB migration adds nullable `users.display_name`.
Registration accepts the field (optional for older clients); login, refresh and
`/auth/me` return it. Authenticated `PATCH /auth/profile` changes only the caller's
name, with live account checks and rate limiting. Explicit identity, email and role
fields are rejected. Name validation uses 1–60 Unicode code points and rejects
control/format characters. Credentials, roles and session policy are unchanged.

The native profile has an initial avatar, name, email and existing role label.
Editing retains input on network or secure-storage failure and closes only after
the server result and updated local session are durable. The canonical PATCH
response is persisted directly, avoiding a fallible follow-up refresh that could
report an old name after a successful write. Names appear in the sidebar and
survive session serialization. Profile edits require connectivity; task/note
synchronization remains separate work.

Migration 002 was applied to the local application database without replacing
accounts. No chosen personal name was invented or assigned to the existing owner.
Tests use fictional profile names. The existing owner's role and unset name were
read back from the local application database after migration; the account remains
intact and can choose its own display name.

Verification: 55/55 server tests passed, including HTTP registration/name editing,
login/refresh persistence, account isolation, rejected privilege fields, Unicode
limits and retrying migration 002 with existing users. The full Flutter suite passed
167 tests, with three opt-in/render cases skipped. Three profile checks were rerun
with real-font rendering at desktop/mobile sizes; network and secure-storage write
failures retain the draft, retry succeeds and reopening restores the saved name.
Analysis reported no issues. The compact edit action row was changed to a wrapping
layout after the full-suite font exposed overflow. Source-size checking passed
230 files; the largest controller remains within the 500-line bound.

Real Flutter dialog images were inspected at 900×900 and 390×844. They are widget
renders with fictional accounts, not automated login to the owner's native account.
Rendered evidence and logs are ignored under `artifacts/profile-name-*`. Native
packaging: Windows Release `j-review` completed successfully and was opened; the
window responds. This separate review build supplies the loopback API as its
initial default so an unset server address does not block local sign-in. Existing
saved server choices are not overwritten. Generated configuration was restored to
review-disabled with no loopback API define afterward. No ordinary release or
Android package was rebuilt, and hosting deployment remains pending. Authentication
dialogs were not automated; the owner chooses their own name in the app.
