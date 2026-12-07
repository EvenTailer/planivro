# Planivro engineering rules

Read `docs/architecture.md`, `docs/engineering-rules.md`, and the relevant setup in `docs/development.md` before changing the project.

## Branches and the installed application

- Work directly in `main` by default during the current single-developer stage. Create a separate branch only when the owner explicitly requests one. Push when the owner requests publication; a local commit does not imply publication or an installed update.
- After each completed application change, build and update the owner's installed application so the existing desktop shortcut opens the current verified version. Documentation-only changes do not require rebuilding identical binaries.
- Windows has one permanent installation at `%LOCALAPPDATA%\Programs\Planivro`. Keep the desktop `Planivro` shortcut pointed at its `planivro.exe`; never point it at a temporary build, review folder or versioned output directory.
- Install the complete Windows bundle, including DLLs and `data/`. If it is running, close it normally and allow pending writes to finish before replacing files. Preserve account stores, drafts, unsent changes, settings and credentials; back up before a storage migration. Do not force-kill it or delete user data to install an update.
- For changes affecting Android, build the matching APK and replace the single delivery file at `artifacts/Planivro-Android.apk`. Preserve application identity and signing identity so the owner can update over the existing installation. Distinguish building an APK from installing and testing it on hardware.
- Prepare the internet-update publication archive using `scripts/prepare-android-update.ps1` and follow `docs/release/android-updates.md`. Upload the versioned APK first and the feed last; verify public HTTPS size/hash before claiming an update is available. A local build, ZIP or Git push does not publish the hosting feed.
- Verify installed files and the shortcut after updating. Keep one current installed Windows bundle and one current delivered APK; remove obsolete review bundles and duplicate packages only after validating the replacement and checking that they are unused. Preserve private backups and useful development caches.
- Report the branch/commit, installed version, verification results and any update or device-testing limits. If installation or packaging fails, state that explicitly; do not present a source-code change or Git push as an updated application. See `docs/development.md` for the local workflow.

## Scope and completeness

- Pending next Android patch handoff: remind the owner to check installation/update on the Huawei MatePad Pro 2024. Verify whether the pre-install owner email/password prompt returns, which system component displays it, and whether the existing app updates without uninstalling or losing data. Never ask for the password. Keep this check pending until the owner confirms the result; do not claim it was fixed by changing Planivro's login screen.
- The owner confirmed live Windows/tablet synchronization works on 2026-12-07. Preserve that working flow; the Huawei installation prompt remains a separate unresolved device check.

- Preserve the feature-based organization and existing state mechanism unless a concrete requirement justifies a change.
- Implement the requested behavior through every affected layer. A screen or local account namespace does not constitute working registration, authorization, or synchronization.
- Distinguish implemented, tested, and planned behavior in reports. Do not silently defer an agreed requirement.

## Size and responsibilities

- Handwritten source files must contain no more than 500 physical lines after formatting, including imports, comments, and blank lines. Classes and components must remain within that bound as well.
- Split by responsibility before reaching the limit. A file below 500 lines can still need separation.
- Do not evade the limit by collapsing formatting, deleting useful comments, splitting a single responsibility into numbered files, or using Dart `part`/extensions solely to distribute an oversized class.
- Generated code and third-party code are exempt; never hand-edit generated code to satisfy the limit. Exact generated filename exemptions are in `scripts/check-source-size.ps1`. Builds, caches, documentation, and the historical HTML prototype are outside this source check.

## Design and data safety

- Apply SOLID in context: cohesive responsibilities, explicit contracts, substitutable implementations, small interfaces, and dependencies toward business abstractions.
- Keep business rules independent of widgets, SQL rows, HTTP responses, and platform APIs. Inject boundary dependencies through constructors; wire concrete implementations at composition boundaries.
- Keep persistence and transport out of widgets. Shared UI must not own writes. Domain layers must not import presentation or data implementations.
- Reuse existing code and SDK facilities. Add abstractions, packages, and layers only for an actual boundary or requirement.
- Preserve transaction boundaries, account isolation, unsent drafts, outbox consistency, errors, and migrations when extracting components.
- Never turn storage/network failures into false success. Do not clear user input until the operation is committed. Keep diagnostic secrets out of user messages and logs.
- Server endpoints must authenticate the caller and authorize record access. Client role flags and user IDs are not proof of permission.

## Verification

- Run `./scripts/check-source-size.ps1` and relevant formatting, analysis, and tests before reporting a code change complete.
- Cover changed behavior, failure/retry paths, and persistence boundaries. Do not replace behavioral assertions with tests that merely mirror the implementation.
- Size checks do not prove SOLID, security, performance, or feature completion; review those separately.
- State any verification limits, including untested physical devices and unimplemented server functionality.
