# Update notice and one-tap download, 2026-12-07

Version 0.1.7+8 adds Android-only foreground update discovery. The bootstrap
owns `AndroidUpdateMonitor`; lifecycle and throttling stay outside the existing
download/installer controller. It checks at launch, every 15 minutes while
visible and on resume with a one-minute throttle. Failed checks retry once per
minute while visible. Once a newer compatible release is known, checks pause
and the icon remains available. Backgrounding stops polling; disposal removes
the timer and lifecycle observer. No connectivity package was added.

The existing Planivro chrome carries a 22px update glyph with an 8px accent dot
beside cloud status. It appears only for a newer compatible release and is
also available on the signed-out welcome screen. That overlay is hidden while
typing. Following Unslop polish guidance, the existing palette and typography
are preserved; there is no pulse, glow, popup or system notification.

Tapping the icon starts the existing cancellable download immediately and opens
progress, without an extra download button press. Before installer handoff,
the existing draft flush, APK identity/version/hash/signing checks still apply.
Source permission and installation confirmation belong to Android. Settings
retains manual check/retry. Opening the installer is not reported as completed
installation; automatic restart is not implemented.

Verification:

- Analyzer and 500-line size check passed (270 handwritten source files,
  largest 490 lines).
- Four new regressions cover startup/poll/resume, offline retry and throttling,
  paused/disposed monitoring, no automatic download, conditional icon presence,
  a single tap reaching progress and installer handoff, and draft flush.
- Full Flutter suite: 205 passed, 5 optional tests skipped. Existing offline,
  persistence, cancellation, corruption and permission retry checks remain.
- Flutter renders inspected at 390×844 and 840×1260, including the dark tablet
  header, signed-out phone and download progress. Desktop header also rendered
  at 1280×800. Evidence: ignored `artifacts/review/update-notice/`.
- Signed Android Release and matching Windows Release are recorded in
  `artifacts/update-notice-*-build.log`. APK signer identity matches the previous
  package. Publication archive JSON, build 8, APK size and SHA-256 were verified.
- Permanent Windows installation updated to 0.1.7+8; all 31 bundle files matched
  the build, and the existing desktop shortcut target was preserved.

Delivery remains `artifacts/Planivro-Android.apk` and
`artifacts/Planivro-Android-Update.zip`, containing `updates/android/` with
`planivro-8.apk`, `latest.json` and `.htaccess`. Upload the APK and headers first,
feed last. Hosting publication is the owner's manual step; it has not been
claimed live. Earlier updater-enabled versions can obtain this release through
Settings after publication. Builds older than the updater need one bootstrap
APK installation.

No physical tablet/emulator installation or browser simulation was performed.
Real Huawei source permission, installation confirmation, in-place data
retention and the pending owner-password prompt still require device checks.
