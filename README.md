# Planivro

A personal app for tasks, weekly planning, notes, and scripts. Built for Windows and Android with offline support and cross-device sync.

## Project structure

```text
app/       Flutter application for Windows and Android
server/    PHP API and MySQL migrations
docs/      Architecture, API contract, and release documentation
```

The application uses a feature-based architecture. Authentication, tasks, notes, search, settings, and owner administration own their presentation and data code. Shared infrastructure lives in `app/lib/core`, and reusable interface components live in `app/lib/shared/ui`.

The architecture supports multiple accounts with separate personal data and cross-device sync. Regular users access their own data; the server-enforced `owner` role can manage all accounts and their content, recovery, sessions, and system settings. Registration, sign-in, and these permissions are planned, not implemented yet.

See [the architecture document](docs/architecture.md) for boundaries, dependency rules, and offline-first requirements.

## Current status

The first local Flutter application is being implemented in `app/`: tasks, weekly planning, user-created lists, and rich-text notes backed by SQLite. This is an early development version, not a production release.

Registration, server-enforced roles, cross-device sync, system reminders, and internet-delivered updates are not implemented yet. The local mutation queue prepares data changes for a future sync protocol; it does not upload them.

## Interactive design prototype

The separate [HTML demo](prototype/planivro-demo.html) explores weekly planning, tasks, notes, and demonstration profiles. See [opening instructions](prototype/README.md), the [implementation plan](docs/prototype/implementation-plan.md), [interface research](docs/prototype/design-research.md), [architecture references](docs/prototype/research-architecture.md), [QA report](docs/prototype/test-report.md), and [independent review](docs/prototype/critical-review.md).

This browser-local prototype is not the Flutter application. It does not implement real authentication, server authorization, cross-device sync, or system reminders. The [team responsibilities](docs/team.md) describe the review process.

## Development setup

Development targets Windows using Windows-native tools.

Install the Flutter stable SDK and the platform tools required for Android and Windows development. Run `flutter doctor` and address the requirements for both targets. The platform projects have already been generated; do not regenerate them over application files.

```powershell
Set-Location app
flutter pub get
flutter analyze
flutter test
flutter run -d windows
```

The PHP API will also need PHP and Composer for local development and validation. Confirm the hosting environment's PHP version and extensions before choosing server dependencies.

The development environment uses Flutter 3.50.1 stable and Dart 3.14.0. See [Windows and Android setup](docs/development.md) for toolchain versions and verification commands, and [app instructions](app/README.md) for local storage and platform builds. Commit application lockfiles (`pubspec.lock` and `composer.lock`) when generated.

## Configuration and private data

Keep credentials, signing keys, local databases, backups, and exports out of Git. Configuration examples may use `.env.example` with placeholder values. Only `server/public` may be exposed as the API document root; keep configuration and private files outside it.

No project license has been selected yet.
