# Engineering rules for Planivro

Agreed project ceiling: **500 physical lines per handwritten source file**, including imports, comments, and blank lines after formatting. A class or component must not exceed that ceiling either. This is the owner's project rule, not a universal numeric requirement from Clean Code or SOLID.

## What we take from Clean Code

The research used the publisher's public material for Robert C. Martin's *Clean Code, Second Edition*, the published sample chapter, the author's explanations of SOLID and Clean Architecture, and official Flutter/Dart guidance. It does not claim a complete reading of the paid book.

Small, clearly named units and a readable organization matter more than meeting a line count. Functions should describe a coherent operation at a consistent level of abstraction. Names should use the product vocabulary: task, occurrence, draft, session, account. Comments explain decisions and constraints; they should not compensate for misleading names. Tests protect behavior while the implementation is improved. These are contextual design guidelines; Planivro's explicit size ceiling is mandatory.

Sources: [Clean Code, Second Edition](https://www.informit.com/store/clean-code-a-handbook-of-agile-software-craftsmanship-9780135398579), [public sample chapter: First Principles](https://www.informit.com/articles/article.aspx?p=3222335), [Effective Dart: Design](https://dart.dev/effective-dart/design).

## SOLID as concrete review questions

| Principle | Rule for Planivro | Review question |
| --- | --- | --- |
| Single responsibility | Separate rendering, session lifecycle, task rules, storage, and administrative policies. | Would two unrelated requirements force changes to this component? |
| Open/closed | Extend at known boundaries, such as notification adapters, without scattering platform checks through task rules. | Can this supported variation be added locally? |
| Liskov substitution | Implementations and test fakes honor the same documented semantics, errors, and guarantees. | Would switching implementation change what successful completion means? |
| Interface segregation | Auth, task storage, synchronization, and owner administration expose focused contracts. | Does this caller depend on methods it never needs? |
| Dependency inversion | Business policies consume boundary contracts; app composition supplies SQLite, HTTP, and platform implementations. | Can the policy be tested without a widget tree or a live server? |

Do not invent an interface for every class. A repository contract is useful at a genuine storage/API/test boundary. A single local formatting helper usually needs no interface or factory. Open/closed does not forbid correcting existing code; Liskov does not mean that unrelated local-database and HTTP primitives must pretend to offer identical offline guarantees.

Sources: Martin's [SRP explanation](https://blog.cleancoder.com/uncle-bob/2014/05/08/SingleReponsibilityPrinciple.html), [SOLID relevance](https://blog.cleancoder.com/uncle-bob/2020/10/18/Solid-Relevance.html), and [dependency rule](https://blog.cleancoder.com/uncle-bob/2012/08/13/the-clean-architecture.html).

## Feature-based structure and layer boundaries

Keep features such as tasks, notes, auth, and administration together. Within a feature, presentation handles the screen and UI state; domain code holds independent business rules when needed; data code handles persistence, mapping, and transport. The application composes those pieces. A shared button is not a place for account state or SQL.

Feature-based organization and layered architecture complement each other: one describes grouping by product capability, the other defines responsibilities and dependency direction. A UI controller may orchestrate a command, but the business policy it invokes must not require Flutter widgets or concrete database rows. Domain code must not import its data or presentation layers.

Constructor injection is sufficient for many current components. Keep the existing ChangeNotifier mechanism while it meets the requirements. Add a use-case layer only where real complexity or reused orchestration warrants it. Do not add empty abstractions or replace state libraries just to make the directory tree look architectural.

Sources: [Flutter architecture recommendations](https://docs.flutter.dev/app-architecture/recommendations), [Flutter architecture guide](https://docs.flutter.dev/app-architecture/guide).

## Components and the size ceiling

- Split widgets into coherent visual/interaction units and extract independent rules into testable functions or classes.
- Extract validation, mapping, recurrence, session management, and storage according to their own reasons to change.
- Keep a useful public interface for each extracted component. Do not expose all private state just to shorten its parent.
- Split test files by behavior or layer. Preserve their names, fault injections, assertions, and test count when moving them.
- Do not use `screen_part_1.dart`, large `part` libraries, artificial inheritance, or code compression to conceal one oversized component.
- Review mixed responsibilities even in a 200-line file. A 499-line file is not a quality target.

The automated check scans handwritten Dart/PHP/SQL/PowerShell and native source files in `app/lib`, `app/test`, the server's `src`, `tests`, `public`, `migrations`, `bin`, `config` directories and `bootstrap.php`, `scripts`, and the listed platform runner/source directories. Known generated suffixes and plugin registrants are excluded explicitly. Generated builds, dependency caches, third-party code, documentation, and the superseded HTML demo are outside this production-source policy. New exceptions require documenting their path and generator, rather than adding an exemption to accommodate handwritten code. Extend the scan roots when adding a new handwritten source location.

## Data ownership, offline work, and errors

Personal records, pending changes, cursors, and drafts are account-scoped. A local task mutation and its outbox entry commit together. Preserve drafts and unsent changes through navigation, retries, upgrades, and account switching. Do not acknowledge an operation as failed after a successful commit merely because an optional subsequent refresh failed.

Synchronizing data and scheduling notifications are separate responsibilities. Retried sync writes need stable operation identities. Conflicts, record deletion, schema changes, and client/server version compatibility require explicit rules and tests; a timestamp comparison alone is not an account or conflict policy.

Return understandable user errors and preserve useful diagnostic context without tokens, passwords, or SQL internals in the UI. Repositories must not swallow persistence failures. Data migrations must preserve existing records and pending work.

## Authentication and authorization are server capabilities

The server authenticates the session, derives the caller's identity, and checks permission for every endpoint and target record. Registration must not accept a client-supplied owner role. UI visibility is convenience, not access control. Owner operations need a distinct target-user context and an audit trail.

Local account separation is not server authentication. Offline content access must have a defined local session policy; privileged server operations must not be authorized from a stale offline role flag. Secrets belong in appropriate secure storage, never Git or ordinary preference files.

Source: [OWASP Authorization Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Authorization_Cheat_Sheet.html). Product-specific account, recovery, and sync requirements remain in [architecture.md](architecture.md).

## Tests, review, and completion

Test independent rules, repository transactions, and view/controller behavior at their boundaries. Include failure, retry, migration, duplicate submission, account isolation, and loss-of-connectivity cases when those behaviors are affected. Use isolated databases and controlled fakes; keep actual widget checks for interaction and real persistence checks for storage semantics.

Automated formatting, analysis, and size checks complement code review. A reviewer must still assess cohesion, contracts, security, and whether all requested layers were delivered. Do not delete meaningful assertions or alter production scheduling to make a test pass.

A feature is complete only when its agreed end-to-end behavior works. For registration, that includes the server endpoint, client integration, validation/errors, account isolation, and appropriate checks. A mock screen, placeholder server directory, or future architecture document is not implementation. Deferred scope must be agreed explicitly and reported.

Before reporting a change complete:

1. Run `./scripts/check-source-size.ps1`.
2. Format changed source files and run relevant static analysis.
3. Run meaningful tests for the affected behavior and integration points.
4. Verify user-facing behavior as the environment and authorization allow.
5. State implemented scope, evidence, and remaining limitations.

The `Source size` workflow applies the same limit on pushes and pull requests once these changes are published. It is a size check, not a full SOLID/security audit or a Flutter/server test pipeline.

## Current code observations, 2026-12-06

The initial size scan found no handwritten application file above 500 lines: `tasks_view.dart` had 459, `task_dialog.dart` 455, `planivro_app.dart` 426, and `workspace_controller.dart` 400. One mixed regression-test file had 502 lines; it was separated into UI and persistence regression files while preserving all scenarios.

Size compliance is not proof of SOLID compliance. The subsequent [SOLID audit](reviews/solid-audit-2026-12-06.md) moved workspace composition into `WorkspaceFactory`, introduced an injected transactional store boundary, extracted feature-domain validation and corrected write/read failure handling. Authentication and synchronization have separate server services; they must not become additional responsibilities of the local workspace facade.

The PHP API now implements registration, server-side authorization/owner administration and the content synchronization protocol. Native Flutter sign-in/profile, secure session storage and account switching are implemented; content enrollment and sync integration remain outstanding. The source rules do not by themselves establish completion of those product flows.

## Verification of this change

The source-size check passed for 58 handwritten source files, with a maximum of 459 lines. Boundary fixtures verified that 500 physical lines pass, 501 fail, and known generated files are excluded. The mixed 502-line test file became a 265-line UI regression file and a 245-line persistence regression file, preserving all eleven original scenarios.

The full regression run exposed an existing cross-week input defect: after automatically revealing a newly added day task in another week, the composer changed the next task's schedule to weekly. A deterministic future-date test reproduced it before the fix. The fix preserves day context for that automatic reveal while retaining normal defaults for explicit week navigation. It adds one regression test without removing the previous checks.

Final results: `flutter analyze --no-pub` passed, and the full test suite passed **57/57**. Logs are under ignored `artifacts/engineering-rules-*.log`; before/after failure evidence is in `artifacts/cross-week-before.log` and `artifacts/cross-week-after.log`. No new native application packages were built in this change. The workflow was prepared locally and has not yet executed on GitHub. This was a targeted size review and rule setup, not a complete certification of existing code against every SOLID principle.
