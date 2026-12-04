# Windows and Android development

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

Keep SDKs outside the repository and OneDrive. Use a short path without spaces or non-ASCII characters for Flutter, for example `%USERPROFILE%\develop\flutter`.

The standard Android SDK location is `%LOCALAPPDATA%\Android\Sdk`. Add Flutter's `bin` and Android SDK's `platform-tools` directories to the user PATH. Set `ANDROID_HOME` to the SDK root. Reopen terminals and editors to pick up user environment changes; an already running Codex process may require full SDK paths until restarted.

Configure the actual installed paths:

```powershell
flutter config --android-sdk "$env:LOCALAPPDATA\Android\Sdk"
flutter config --jdk-dir '<installed-JDK-21-directory>'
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

Google Maven's default endpoint also returned HTTP 404 for the verification project's Android Gradle Plugin. The same artifact was available through Google's HTTPS CDN. Planivro's local Gradle configuration therefore uses `%LOCALAPPDATA%\Planivro\gradle`, separate from the default `%USERPROFILE%\.gradle` used by other projects.

Before Android builds in a development terminal, set:

```powershell
$env:GRADLE_USER_HOME = Join-Path $env:LOCALAPPDATA 'Planivro\gradle'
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

For Android commands on this computer, set `$env:GRADLE_USER_HOME = Join-Path $env:LOCALAPPDATA 'Planivro/gradle'` in the invoking process so the scoped repository fallback above applies. Do not change the global Gradle configuration of other projects. No PHP or Composer installation is included in this Flutter environment setup.

Some Windows installations cannot create plugin symlinks without Developer Mode. The repository helper `scripts/prepare-windows-plugin-links.ps1` can create local NTFS junctions for dependencies listed in `app/.flutter-plugins-dependencies`. Run it after a failed `flutter pub get`, then retry. It validates the Pub cache target paths and only writes inside the generated plugin folder. It does not enable Developer Mode or change Windows permissions.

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

Generated CMake files can now refer to that alias. Recreate the verified alias or regenerate local build configuration before a later native build if the temporary link has disappeared. Do not clean or replace a running application's build directory to address this. The completed Release bundle is under `app/build/windows/x64/runner/Release`; keep its executable, DLLs and `data/` directory together. The existing Debug bundle was left untouched.
