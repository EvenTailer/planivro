# Planivro engineering rules

Read `docs/architecture.md`, `docs/engineering-rules.md`, and the relevant setup in `docs/development.md` before changing the project.

## Scope and completeness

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
