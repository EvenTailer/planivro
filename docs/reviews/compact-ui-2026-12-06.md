# Compact interface, settings and owner controls

## Implemented

- Smaller Windows controls and plain profile/navigation rows.
- Compact board headers and add actions, transparent columns, no empty full-height weekly or undated panels.
- The calendar icon opens a date picker; returning to the current week is labeled separately.
- General task creation defaults to today; column creation fixes the chosen day and removes unrelated scope choices.
- A compact priority menu and a shorter task form preserve draft/error/retry behavior.
- Persistent light, dark and system themes, including semantic editor surfaces and readable formatting controls.
- A separate owner section lists users and audit events, with account blocking/unblocking, session revocation and recovery actions.
- Owner requests use authenticated owner routes with server authorization. Expired confirmation opens password/MFA reauthentication; ordinary users are denied by the real API.

## Verification and limits

Flutter analysis and the source-size guard pass. The real HTTP checks cover two
isolated user accounts, owner MFA, reading users/audit and ordinary-user denial.
Widget scenarios cover calendar clicks, context-specific dates, theme persistence,
write failure and dark-toolbar contrast. Rendered Flutter screens were inspected
at 1440, 900 and 390px widths; the Windows release also opened its calendar during
native UI verification with a separate review database.

Final verification: 119 Flutter tests passed with live account/owner checks
enabled; the optional rendering test passed separately. All 179 handwritten
source files satisfy the 500-line ceiling (largest: 469). The Windows
`compact-preview` release built successfully and includes runtime data and native
plugins. The development provisioning script passes PHP syntax validation.

Local owner instructions are generated outside Git in
`D:/program/progrmming/cache/planivro-development/LOCAL-OWNER-ACCOUNT.txt`.
No hosting deployment occurs. Physical Android hardware is untested here. Content
sync, system reminders, internet updates and the complete owner content/role editor
remain separate work. This owner UI exposes user management and the first 50 audit
events, not the entire administrative API.
