# Planivro application

Native Flutter application for Windows and Android. The first iteration provides local tasks, weekly planning, lists and rich-text notes. Features live under `lib/features`; SQLite and workspace coordination live under `lib/core/database`.

## Develop on Windows

Use Flutter 3.50.1 / Dart 3.14.0 and the checked-in dependency lockfile.

```powershell
flutter pub get
flutter analyze
flutter test
flutter run -d windows
flutter build windows --debug
flutter build windows --release
flutter build apk --debug --target-platform android-arm64
```

If Flutter reports missing Windows plugin symlink support on this computer, run `../scripts/prepare-windows-plugin-links.ps1`, then retry `flutter pub get`. The helper creates junctions only inside the generated Windows plugin directory; it does not change Windows security settings. See `../docs/development.md` for the scoped Android SDK/Gradle configuration used on this computer.

## Data and current limits

SQLite is stored in the platform application support directory under `Planivro/workspace_local.sqlite`. Tasks, recurrence exceptions, lists, rich-text Quill Delta documents, and the local mutation queue persist there. Deleting a list retains its tasks. Each repeated occurrence can be completed or moved independently.

Version 0.1.1 adds schema 2 with a separate account-scoped task draft. Unsent titles and parameters survive navigation and restart; creating a task and clearing its submitted draft are atomic. Drafts do not enter the sync outbox. The upgrade from schema 1 is additive; older binaries are not intended for reopening a migrated workspace. Close the old app yourself before switching to a newer version.

For background build verification without overwriting an open Release bundle, the current Flutter SDK supports `flutter build windows --release --flavor ux-round3 --no-pub`. Its bundle is placed under `build/windows/x64/ux-round3/runner/Release`. The flavor is an output separation for review, with the same application data model and no separate server environment.

The initial workspace is local and has no password or authenticated identity. An account namespace in storage is a foundation for future account separation, not an authorization mechanism. Do not treat it as a production account system.

System notifications, registration, owner administration, the PHP synchronization API, recovery, and online app updates are still to be implemented. Builds are development builds; Android hardware behavior must be tested on a tablet before release. Keep the whole Windows build directory together because the executable depends on neighboring libraries and assets.
