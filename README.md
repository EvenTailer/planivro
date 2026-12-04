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

This repository contains the initial directory structure and architecture documentation. Empty directories use `.gitkeep` files so Git can track them. The application and API are not implemented or runnable yet.

## Development setup

Development targets Windows using Windows-native tools.

Before generating the Flutter project, install the Flutter stable SDK and the platform tools required for Android and Windows development. Run `flutter doctor` and address the requirements for both targets.

The PHP API will also need PHP and Composer for local development and validation. Confirm the hosting environment's PHP version and extensions before choosing server dependencies.

The initial development environment uses Flutter 3.50.1 stable and Dart 3.14.0. See [Windows and Android setup](docs/development.md) for toolchain versions and verification commands. Application dependencies have not been selected yet. Commit application lockfiles (`pubspec.lock` and `composer.lock`) when they are generated.

## Configuration and private data

Keep credentials, signing keys, local databases, backups, and exports out of Git. Configuration examples may use `.env.example` with placeholder values. Only `server/public` may be exposed as the API document root; keep configuration and private files outside it.

No project license has been selected yet.
