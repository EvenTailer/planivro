# Android updates through Planivro

## User flow and current deployment boundary

Version 0.1.5+6 introduces an Android-only update dialog in Settings and on the
signed-out welcome screen. One initial APK installation is necessary to obtain
this updater. Subsequent releases can be checked and downloaded from the app;
Android still asks the user to confirm installation.

Version 0.1.7+8 adds a quiet foreground monitor and an update icon in the
workspace header and signed-out welcome screen. It checks at launch, on return
to the foreground, and every 15 minutes while visible. Failed checks retry
while visible on a 15-second timer, so the app can recover when connectivity
returns. Polling pauses in the background and stops once a newer compatible
release is known. After the system installer opens, returning to the app also
checks the installed version again. No APK downloads without an explicit tap.
The icon opens progress
and starts download/install handoff immediately; Settings remains a manual
fallback. Unknown-source permission and final installation remain Android
system confirmations. Automatic restart is not implemented or promised.

The client uses `https://api.gramilya.xyz/updates/android/latest.json`.
The deployment archive is prepared locally; hosting publication and an actual
Huawei MatePad Pro 2024 update remain separate required checks. An absent feed
is shown as unpublished, never as proof that the installed version is current.
This does not resolve Huawei's pre-install owner-password prompt.

Starting with 0.1.23+24, the updater can download a smaller binary patch if
the installed single APK matches the base build number and SHA-256 in the
feed. Older clients download the full APK for their first update. Clients
with a different base or a missing, invalid or corrupted patch automatically
download the full APK. Cancellation stops the current transfer.

## Prepare and publish a release

1. Increase both the version and monotonically increasing build number in
   `app/pubspec.yaml`. Build the APK using the existing signing identity.
   Changing that identity prevents an ordinary in-place update.
2. Run the publisher with the installed Java/build-tools paths:

   ```powershell
   ./scripts/prepare-android-update.ps1 `
     -ApkPath artifacts/Planivro-Android.apk `
     -BaseApkPath 'path/to/the-previous-published.apk' `
     -BuildToolsDirectory 'D:/program/progrmming/sdk/android/build-tools/36.0.0' `
     -OutputZip artifacts/Planivro-Android-Update.zip `
     -Notes 'Описание изменений для пользователя.'
   ```

   Set process-local `JAVA_HOME` to the configured JDK if `apksigner` needs it.
   The script verifies APK signing and identity, extracts version/minimum SDK,
   calculates size/SHA-256 and packages `updates/android/` with the APK, feed and
   Apache headers. With an optional `-BaseApkPath`, use the exact previous APK
   distributed to tablets. Dart must be on PATH and app dependencies resolved.
   The script checks the base package and signer, reconstructs the signed
   target to verify the patch, and includes it only when smaller than the APK.
   The script refuses to overwrite an existing archive.
3. Upload `updates/android/planivro-<build>.apk`, the versioned `.delta` when
   present, and `.htaccess` under the API public document root. Existing API
   files and configuration stay in place. Verify the APK and patch sizes and
   hashes over HTTPS, then atomically replace `updates/android/latest.json`
   last. Treat versioned artifacts as immutable. On non-Apache hosting
   configure matching MIME types and no-cache for `latest.json`.
4. Fetch the public feed without authentication and verify status 200, JSON,
   package/version, artifact sizes and SHA-256 values, and cache headers.
   No redirects are supported. The PHP router lets real static files pass.
5. On the tablet, update without uninstalling. Confirm account, tasks, notes,
   drafts and offline outbox survive. Check cancel/retry, source permission,
   final Android installation confirmation, restart and reported version.
   Record whether Huawei's owner-email/password prompt recurs and which system
   component displays it. Never request the owner's password.

For later releases, replace the local publication ZIP only after the newly
built APK has been verified. APKs, ZIPs and logs remain ignored build artifacts.
Git publication and hosting publication are separate operations.

## Delivery and trust boundaries

The versioned format-1 feed contains `packageName`, `version`, `versionCode`,
`minimumSdk`, `file`, `sizeBytes`, `sha256` and optional `notes`. Only the exact
`planivro-<versionCode>.apk` name in the same HTTPS directory is accepted.
The optional `delta` object contains `fromVersionCode`, `baseSha256`, `file`,
`sizeBytes` and `sha256`. Its filename is `planivro-<from>-to-<versionCode>.delta`.
The patch copies unchanged byte ranges from the original APK and supplies the
changed bytes. The verified output must match the full signed APK byte for
byte and goes through the same installation path.
Metadata is limited to 16 KiB and packages to 300 MiB. Downloads have timeouts,
progress, cancellation and partial-file cleanup. Failed downloads never open
the installer or replace a previously completed cached file.

Before invoking the installer, the client flushes local pending edits; failure
blocks installation. The native bridge checks the exact private-cache file,
length, SHA-256, package identity, higher build number, supported SDK and
matching signer certificates. Android's system installer verifies and installs
the APK. The FileProvider grants temporary read access only to the updates
cache. Opening the installer is never reported as successful installation.

This channel is for directly distributed APKs. Signing remains the existing
development configuration; preserve and protect its key for current users.
Signer rotation is not supported by the bridge. A future store release needs
its own production signing/distribution policy and store update mechanism;
the direct APK updater is not a claim of store-policy compatibility.

Windows keeps the existing local verified bundle replacement workflow.
No Windows internet updater or server database migration is included.
