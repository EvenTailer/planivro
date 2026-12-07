# Android internet-update increment, 2026-12-07

Implemented in 0.1.5+6: Android Settings/welcome entry, explicit HTTPS release
check, cancellable bounded download, retry, draft flush and native installer
handoff. Identity, higher build, minimum SDK, private path, file size/hash and
matching signer certificates are checked. Android owns installation confirmation;
the UI does not claim that opening the installer completed installation.

Prepared delivery: `artifacts/Planivro-Android.apk` and
`artifacts/Planivro-Android-Update.zip` containing `updates/android/`.
The owner chose to publish using the hosting file manager. The feed is therefore
not claimed deployed or tested online. See the [publication procedure](../release/android-updates.md).

Verification:

- Flutter analyzer passed; source size check passed, 265 handwritten files,
  largest 498 lines.
- Full Flutter suite: 197 passed, 5 optional environment-dependent tests skipped.
- Seven new tests cover manifest validation, real loopback HTTP download,
  redirects/interruption, unpublished/current versions, blocked persistence
  flush, permission retry/cache reuse, signature failure/redownload,
  cancellation/duplicate actions and the actual dialog.
- Dialog interaction/render test passed at 390×844, 840×1260 and 1200×800;
  phone/tablet images inspected. Render evidence is under ignored
  `artifacts/review/android-updates/`. These are Flutter widget renders, not a
  browser simulation or physical Android execution.
- Android Release built successfully. APK signature verified and signer digest
  matched the previous delivered APK. Publication archive metadata, size and
  SHA-256 matched the delivered APK. Publisher exercised on the Cyrillic source
  path, with temporary staging restricted to a validated sibling of its output.
- Windows Release built and all 32 installed bundle files matched their build
  sources. Permanent installation reports 0.1.5+6; existing shortcut verified.

No tablet/emulator was connected. Real Android package permission, archive
signer API, installer launch, in-place upgrade/data retention and Huawei's
pre-install owner-password prompt require the owner's next-device check.
The first updater-enabled APK must still be installed once; later versions use
the hosted feed after publication. Signing is still the existing development
identity, and Windows has no internet updater in this increment.
