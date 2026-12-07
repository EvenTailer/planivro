# Production connection and required sign-in

User builds pin `https://api.gramilya.xyz/v1`. Connection controls are omitted
from both the embedded sign-in screen and account dialog. Release/profile builds
ignore URL overrides and anonymous-review flags. Debug tooling requires explicit
`PLANIVRO_DEVELOPER_TOOLS=true`; anonymous review additionally requires the old
review flag. These flags do not confer owner permissions.

Secure account storage enforces the production endpoint at the composition
boundary. A saved session for another server is not reused or transmitted to
production. Its stored record is left intact until a successful durable sign-in;
local databases and drafts are not removed. Production sessions retain their
server/user workspace identity. Network or secure-storage failures cannot grant
workspace access. Existing authenticated offline access is preserved.

The existing Planivro styling is retained. Following Unslop's polish guidance,
the only visual change is removing technical connection controls from the user
flow; typography, theme colors, branding and authentication actions stay intact.
Unslop attribution is recorded in DESIGN.md.

## Verification

- Four new connection/access tests pass: fresh install and restart, foreign-server
  session isolation, failed network/secure save and retry, and desktop/mobile
  sign-in with no connection controls or anonymous escape.
- Existing focused authentication/profile tests: 24 passed in the first focused
  run; the corrected new fixture then passed all four new tests.
- Full Flutter suite: 169 passed, three skipped, two failed. Failures are
  `sidebar_board_position_test.dart` (restored scroll offset) and
  `tasks_board_layout_test.dart` (assumes Sunday is initially visible). Both tests
  and their 70 transitive project source dependencies are unchanged from HEAD;
  neither imports any source modified in this change. This is not a claim that
  the full suite passes. Kanban behavior was not changed by this task.
- Flutter analyzer, Dart formatting and 232-file source-size check pass.
- Desktop 1200×900 and mobile 390×844 sign-in renders were inspected with actual
  Manrope and Material icon fonts; no server field, close button or overflow.
  Images are in local `artifacts/production-auth/`.
- Windows Release `k-prod/runner/Release` built with no developer Dart defines.
  The actual executable was launched and its window inspected: the previously
  enrolled production account reopened its workspace. No password entry, logout
  or owner data mutation was automated. The previous minimized review window
  remains open; it was not force-terminated.

## Limits

Android hardware and APK installation were not tested. Native first-login/logout
interactions were covered with widget/controller tests rather than entering the
owner's credentials through UI automation. Content synchronization and production
registration/mail enablement are separate outstanding work, not completed here.
