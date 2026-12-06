# Theme states and authenticated startup — 2026-12-06

Starting commit: 31d8882. This increment responds to the owner's screenshots of indistinguishable completed cards, incomplete theme controls, repeated characters and unsigned access to the workspace.

## Changes

- All fourteen appearances have coordinated neutral surfaces, selection colors, control surfaces, outlines, switches, chips and popup menus in light and dark modes. Control corner treatment follows the appearance, including pill controls for glass. Essential secondary text was darkened/lightened after a contrast regression caught a near-threshold pair.
- Completed occurrences use a distinct quiet surface/outline and visible “Выполнено” label, in addition to a check and crossed-out title. This applies to the occurrence state, preserving independent recurring completion. Active list color is retained; completion does not change stored task priority/list data.
- The upper planning cover contains no image. Every illustration, including Naruto and the original ocean traveler, appears only behind the board. The header uses the appearance's calm color; glass adds a restrained tonal material treatment.
- Glass blur is local to each translucent column, rather than blurring the entire wallpaper. Fine material highlights and rounded card borders add depth. Header surfaces maintain readable dates over bright wallpaper; text and interactive children are never passed through the blur filter.
- Ordinary application startup requires an authenticated session. No unauthenticated local database is opened by the production account/workspace controller. Login opens the account-scoped workspace; logout detaches it and returns to authentication. An unfinished MFA session does not open data. The authentication entry has no close button or route-back bypass and reuses the existing registration, verification and recovery forms/API.
- Local owner testing is a separate build with compile-time `PLANIVRO_LOCAL_REVIEW=true`, visibly labelled “Локальная проверка · без аккаунта”. The default is false. Command-line database selection is not an access switch. This is a local development build, not an owner identity or a server authorization grant; existing server permissions remain authoritative.

## Evidence

- Full Flutter suite: 143 passed, 3 opt-in skips. The later MFA/startup targeted run passed all four tests.
- Explicit real Flutter render: 1 passed, no interaction warnings after targeting the status menu item directly.
- The 28 appearance/mode states were rendered with active and completed tasks side by side, then visually reviewed on seven contact sheets. Naruto dark, glass dark and the phone authentication entry were also inspected at full size.
- A widget audit checks distinct actual Material card surfaces, completion labels, image-free planning covers, completed-text contrast >=4.5:1 and 28 unique control selection surfaces. The existing palette test checks active-card/cover contrast for all modes.
- Auth tests exercise the real login form with an isolated transport/vault, failed navigation-back bypass, logout, no production local opens, explicit review access and unfinished MFA. Existing account/draft/failure/isolation tests remain in the full suite.
- Final analyzer: no issues. Source-size check: 208 handwritten files pass, maximum 469 physical lines. Runtime artifacts and logs remain ignored under `artifacts/theme-audit-final`, including all 28 full captures, seven HTML/PNG review sheets and authentication at 390/1440px.

Windows production and local-review Release builds both passed configure/build/install in separate `theme-production` and `theme-local-review` directories. The production executable was launched with an isolated review database path: its actual native window exposed only the authentication form, with no close-to-workspace action; the guest database file was not created. The owner-review executable was built separately with a verified compile-time true flag. Generated configuration was subsequently restored and decoded/verified as false.

The existing default CMake cache still references the former Visual Studio installation. Flutter successfully generated each explicit compile-time flag, which was decoded/verified; separate CMake directories then used the installed toolchain without changing global configuration. No production server deployment, account role changes or migration was performed. Physical Android, native screen-reader behavior and device GPU performance remain unverified. The API endpoint must be configured for online account actions, using the existing connection settings.
