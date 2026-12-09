# Windows and Android development

## Installed application and branch workflow

Work directly in `main` by default during the current single-developer stage.
Create a separate branch only when the owner explicitly requests one. Push when
the owner requests publication. Builds, local installation, commits and pushes
are separate operations; report which actually completed.

After a completed application change, update the single Windows installation at
`%LOCALAPPDATA%\Programs\Planivro`. The desktop `Planivro` shortcut targets
`planivro.exe` there and must remain stable across updates. Copy the entire
verified Release bundle, including its DLLs and `data/`, after the running app
has closed normally and flushed its drafts. Verify the installed files and
shortcut before removing obsolete build bundles. Never use a forceful process
termination or remove account data as an update step. Documentation-only edits
do not require rebuilding unchanged binaries.

For Android-affecting changes, build the matching APK and retain one delivery
file, `artifacts/Planivro-Android.apk`. Keep the package and signing identity
compatible with an in-place update. Building and delivering this file does not
prove installation or behavior on the owner's tablet. The existing signing
configuration remains a development configuration, not a distribution release.

The current installed version is 0.1.14+15. Old review bundles were removed on
2026-12-07; they are not launch locations. Local user stores and private backups
remain separate from the installed bundle. Android checks for updates quietly
and shows a header/welcome icon only for a newer compatible release. Tapping
starts the in-app download flow with system installation confirmation; see
[Android publication](release/android-updates.md). Hosting publication and a
physical tablet update must be verified separately. Windows still uses the
local build/install workflow above.

User builds connect exclusively to `https://api.gramilya.xyz/v1`, require sign-in and hide connection settings. Saved sessions for another server require a new sign-in; their local databases are preserved. Existing sessions for the production server retain their workspace identity. Release/profile builds ignore developer URL and anonymous-review flags. Runtime `--review-database` does not bypass authentication.

Registration, email verification and password recovery are hidden by default in
the client. Once production email delivery is verified, build with
`--dart-define=PLANIVRO_PASSWORD_RECOVERY_ENABLED=true` to expose password recovery.
The separate `PLANIVRO_ACCOUNT_MAIL_ACTIONS` flag also exposes registration and
email verification. The server enforces its mail and registration settings.

Debug builds may explicitly enable `--dart-define=PLANIVRO_DEVELOPER_TOOLS=true` to expose connection settings and honor `PLANIVRO_API_URL`. Anonymous local review additionally requires `--dart-define=PLANIVRO_LOCAL_REVIEW=true`; neither flag enables this in release builds. These switches are development tools, not owner authorization. Authenticated account workspaces synchronize content using the configured API.

Run `scripts/test-sync-local.ps1` with a PHP binary, Flutter binary and a dedicated
`planivro_test*` database; provide `PLANIVRO_TEST_DB_PASSWORD` privately in the
process environment. It starts a loopback-only PHP server, provisions disposable
test identities in that schema, runs a two-device disk/HTTP test, stops its server
and restores environment overrides. It never targets the hosted owner database.

## Toolchain baseline

Environment prepared on 2026-12-04. These versions describe the initial validated setup; update this document when deliberately upgrading the toolchain.

| Component | Version |
| --- | --- |
| Flutter | 3.50.1, stable channel |
| Dart | 3.14.0, bundled with Flutter |
| Visual Studio Build Tools 2022 | 17.14.45, C++ desktop tools |
| Windows SDK | 10.0.26100.0 as reported by Flutter |
| Android Studio | 2026.2.2.11 |
| Java for Flutter Android builds | Microsoft OpenJDK 21.0.13.1 LTS |
| Android SDK Platform | API 36 |
| Android Build Tools | 36.0.0 |
| Android NDK | 28.2.13676358 |
| Android CMake | 3.22.1 |
| Active Android command-line tools | 19.0, Java sdkmanager |
| Gradle in the verification project | 9.5.0 |
| Android Gradle Plugin in the verification project | 9.3.1 |
| VS Code Flutter and Dart extensions | 3.148.0 |

## Installation layout

### Current local paths (2026-12-05)

The development tools and caches on this computer were relocated under `D:\program\progrmming`. The source repository stays in its existing OneDrive folder on C: by the owner's choice.

| Component | Physical location |
| --- | --- |
| Flutter and Dart | `D:\program\progrmming\sdk\flutter` |
| Android SDK, NDK, CMake, platform tools | `D:\program\progrmming\sdk\android` |
| Android Studio | `D:\program\progrmming\android-studio` |
| JDK 21 | `D:\program\progrmming\jdk-21` |
| Visual Studio Build Tools 2022 | `D:\program\progrmming\build-tools` |
| Windows SDK | `D:\program\progrmming\windows-kits-10` |
| Planivro Gradle cache | `D:\program\progrmming\cache\planivro-gradle` |
| Dart package cache | `D:\program\progrmming\cache\dart-pub` |
| Generated application builds | `D:\program\progrmming\cache\planivro-build` |
| Generated application Dart tool state | `D:\program\progrmming\cache\planivro-dart-tool` |

Existing C: SDK/cache paths and the application's `build` and `.dart_tool` directories use NTFS junctions to preserve existing references. The user PATH, `ANDROID_HOME`, `PUB_CACHE`, and Flutter SDK/JDK configuration use the new locations. Windows Installer metadata and operating-system components still use C:.

Build Tools were reinstalled with their saved component configuration; their version remains 17.14.45. Other relocated directories were copied and verified before switching the old paths. Local migration logs and configuration snapshots are in `D:\program\progrmming\migration-logs`; machine migration scripts and logs are not tracked in this repository.

### Setup conventions

Keep SDKs outside the repository and OneDrive. Use a short path without spaces or non-ASCII characters for Flutter, for example `%USERPROFILE%\develop\flutter`.

The standard Android SDK location is `%LOCALAPPDATA%\Android\Sdk`. Add Flutter's `bin` and Android SDK's `platform-tools` directories to the user PATH. Set `ANDROID_HOME` to the SDK root. Reopen terminals and editors to pick up user environment changes; an already running Codex process may require full SDK paths until restarted.

Configure the actual installed paths:

```powershell
$devRoot = 'D:\program\progrmming'
flutter config --android-sdk (Join-Path $devRoot 'sdk\android')
flutter config --jdk-dir (Join-Path $devRoot 'jdk-21')
```

Flutter's JDK selection is independent of Android Studio's bundled runtime. The initial setup uses JDK 21 for Gradle compatibility.

Install the Desktop development with C++ workload in Visual Studio, or the corresponding C++ workload and recommended components in Build Tools. Flutter requires the compiler, CMake, and Windows SDK.

## Android download compatibility

During setup, direct `dl.google.com` SDK downloads returned HTTP 404. Downloads worked through Google's HTTPS CDN at `https://redirector.gvt1.com/edgedl/android/repository/`.

Command-line tools 24 redirected sdkmanager operations to the new Android CLI, which also failed to reach its repository. Tools 24 are retained separately; the active `cmdline-tools/latest` installation uses official tools 19.0 for compatibility. Archive checksums were verified against Google's SDK catalog. Do not automatically replace the active tools until the new CLI's download path has been verified.

For SDK maintenance when the default download host fails, use a temporary PowerShell-session setting:

```powershell
$env:JAVA_HOME = '<installed-JDK-21-directory>'
$env:SDK_TEST_BASE_URL = 'https://redirector.gvt1.com/edgedl/android/repository/'
& "$env:LOCALAPPDATA\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat" --list
```

`SDK_TEST_BASE_URL` is an internal SDK-tools override, not a stable public configuration API. It was not set globally. The normal `flutter doctor -v` check also succeeds without it.

## Scoped Google Maven fallback

Google Maven's default endpoint also returned HTTP 404 for the verification project's Android Gradle Plugin. The same artifact was available through Google's HTTPS CDN. Planivro's local Gradle configuration therefore uses `D:\program\progrmming\cache\planivro-gradle`, separate from the default `%USERPROFILE%\.gradle` used by other projects.

Before Android builds in a development terminal, set:

```powershell
$env:GRADLE_USER_HOME = 'D:\program\progrmming\cache\planivro-gradle'
```

This setting is session-local, not a user or system environment variable. The directory's `init.d/google-cdn.gradle` supplies the Google CDN fallback for plugin and dependency repositories, including Flutter's included Gradle build. On a new machine that has the same download issue, create that file with:

```groovy
def googleCdn = 'https://redirector.gvt1.com/edgedl/android/maven2/'
gradle.beforeSettings { settings ->
    if (settings.pluginManagement.repositories.isEmpty()) {
        settings.pluginManagement.repositories.gradlePluginPortal()
    }
    settings.pluginManagement.repositories.maven { url = googleCdn }
}
gradle.settingsEvaluated { settings ->
    settings.dependencyResolutionManagement.repositories.maven { url = googleCdn }
    def useProjectRepositories = settings.dependencyResolutionManagement.repositoriesMode.get() == org.gradle.api.initialization.resolve.RepositoriesMode.PREFER_PROJECT
    gradle.beforeProject { project ->
        project.buildscript.repositories.maven { url = googleCdn }
        if (useProjectRepositories) {
            project.repositories.maven { url = googleCdn }
        }
    }
}
```

When initializing the real Flutter application, confirm how the editor and build commands inherit this scoped configuration. Do not copy the fallback into global Gradle settings for unrelated projects.

After relocating the cache to D: while retaining the source checkout on C:, the local Planivro Gradle home also contains `gradle.properties` with `kotlin.incremental=false`, `org.gradle.workers.max=2`, and `org.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=1G -Dfile.encoding=UTF-8`. This avoids the observed Kotlin incremental-cache failure across the two drive paths and limits background build resource use. These are local settings in the scoped cache, not changes to other projects' Gradle configuration. See [Kotlin compilation and caches](https://kotlinlang.org/docs/gradle-compilation-and-caches.html).

For temporary files created during local verification, the invoking process uses `TEMP` and `TMP` under `D:\program\progrmming\cache\temp`. Windows-wide temporary-directory settings are unchanged.

## Verify the environment

```powershell
flutter --version
flutter doctor -v
flutter devices
adb devices -l
```

An empty `adb devices` list means no Android device is connected. To run on a physical tablet, enable developer options and USB debugging, connect it, and approve the computer on the tablet. An emulator is optional and has not been configured in the initial setup.

The native project is initialized in `app/`. Run application checks there:

```powershell
Set-Location app
flutter pub get
flutter analyze
flutter test
flutter build windows --debug
flutter build apk --debug --target-platform android-arm64
```

For Android commands on this computer, set `$env:GRADLE_USER_HOME = 'D:\program\progrmming\cache\planivro-gradle'` in the invoking process so the scoped repository fallback above applies. Do not change the global Gradle configuration of other projects. No PHP or Composer installation is included in this Flutter environment setup.

Some Windows installations cannot create plugin symlinks without Developer Mode. The repository helper `scripts/prepare-windows-plugin-links.ps1` can create local NTFS junctions for dependencies listed in `app/.flutter-plugins-dependencies`. Run it after a failed `flutter pub get`, then retry. It validates the Pub cache target paths and only writes inside the generated plugin folder. It does not enable Developer Mode or change Windows permissions.

The helper respects `PUB_CACHE` and recognizes a compatibility junction at the cache root. When dependency metadata points to a new validated cache location, it replaces only outdated generated links, leaving package contents intact.

## Initial verification results

- `flutter doctor -v`: no issues found, including without the temporary SDK CDN override.
- Separate empty Windows/Android project: `flutter analyze` passed.
- `flutter build windows --debug`: Windows executable built successfully.
- `flutter build apk --debug --target-platform android-arm64`: Android APK built successfully using the scoped Gradle configuration above.
- No tablet was connected and no emulator was configured. Installation, launch, notifications, and device-specific behavior have not been tested on Android hardware.

These initial checks validate the development toolchain, not Planivro features. The application's own platform projects have since been generated. Application validation results belong in `docs/reviews/native-first-iteration.md` and must distinguish automated tests, native Windows inspection, Android builds, and tablet testing.

## Windows Release build from a Unicode project path

The 4 December 2026 Release build encountered an AOT toolchain error: `app.dill` existed, but the compiler attempted to read a corrupted Cyrillic project path. An ASCII NTFS junction to the same `app/` directory allowed AOT compilation. This is a path alias, not another checkout or a relocation; source files and output remain in the original project.

For this local run the alias was `%TEMP%/planivro-build-20261204`. Its target was verified before reuse. `flutter build windows --release --no-pub` ran from the alias with process-scoped `CMAKE_BUILD_PARALLEL_LEVEL=2`. Missing generated `windows/flutter/ephemeral/cpp_client_wrapper` sources were copied from the installed SDK's `bin/cache/artifacts/engine/windows-x64/cpp_client_wrapper`; no SDK files, security settings or global Flutter configuration were changed. MSBuild emitted non-fatal MSB8029 warnings about the temporary alias.

## Relocation verification (2026-12-05)

After relocation and approved duplicate cleanup, `flutter doctor -v` reported no issues. `flutter analyze --no-pub` passed, and the selected persistence/migration tests passed **11/11**. The Android arm64 debug APK and Windows Release `migration-check` bundle were built successfully; APK/PE headers and required Windows bundle assets were checked without launching application windows. Build Tools remained at 17.14.45 and reported no reboot requirement.

The existing ASCII source alias was reused for both platforms, keeping the actual repository in its original location. Android's path check rejects the original Cyrillic path; the scoped Kotlin setting above resolved the subsequent incremental-cache failure. The first Windows packaging attempt found a missing generated `build/windows/app.so`; running the SDK's normal desktop assemble stage regenerated it, after which the complete Windows build passed. No application feature code was changed.

The final measured free space on C: increased from **23.02 GiB to 45.80 GiB**, a net recovery of **22.78 GiB**. Configuration snapshots, copy/verification logs, and completion details are retained under `D:\program\progrmming\migration-logs`. Device installation and physical-tablet behavior were not tested by these build checks.

Generated CMake files can now refer to that alias. Recreate the verified alias or regenerate local build configuration before a later native build if the temporary link has disappeared. Do not clean or replace a running application's build directory to address this. The completed Release bundle is under `app/build/windows/x64/runner/Release`; keep its executable, DLLs and `data/` directory together. The existing Debug bundle was left untouched.
