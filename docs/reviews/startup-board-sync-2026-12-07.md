# Startup, board position and quiet synchronization

## Changes

- Task creation previously aligned the target column to the left and then used
  an ancestor-wide `Scrollable.ensureVisible`, moving a day already in view.
  Reveal now scrolls horizontally only as far as needed for an off-screen day.
  The newly created card remains first in its column and is revealed vertically.
- Background sync no longer animates the header spinner or changes its tooltip
  to an active-progress message. Explicit retries still show progress. Errors
  remain visible until an exchange succeeds, and conflicts/pending work retain
  their status. The foreground polling interval is unchanged at 20 seconds.
- Empty change-feed pages commit their cursor without refreshing the workspace;
  incoming changes and push acknowledgements still refresh content.
- Startup adds one 850ms appearance of the existing mark and Manrope wordmark.
  Initialization stays mounted behind it, and reduced motion skips the entrance.
  Saved sessions retain their workspace access; signed-out users see a responsive
  sign-in/registration panel. Keyboard-driven layout changes preserve form input.
- Registration uses the existing API, validation and mail-verification flow.
  Production registration/mail policy has not been enabled by this UI change.
  MFA remains available without presenting it as an owner-only installation step.
- Application version is 0.1.3+4. No server source, account permissions, SQLite
  schema, package identity or signing identity were changed.

## Verification

- Flutter analyzer: no issues. Formatting and source-size checks pass for 253
  handwritten files; the largest remains 498 lines.
- Full suite: 189 passed, four skipped, no failures. This includes the optional
  native render fixture, enabled for this run.
- Regressions verify Tuesday creation without a board shift, retained position
  after refresh, continued off-screen reveal, quiet background versus manual
  progress, and no content refresh after an empty pull.
- Startup/entry checks cover the one-time entrance, disabled motion, 1200x900,
  840x1260 and 390x844 layouts, form input surviving keyboard appearance, and a
  registration request without client-supplied privilege fields.
- Actual Flutter entry renders were inspected with Manrope and Material fonts;
  previews are in ignored `artifacts/startup-preview`.
- Windows and Android Release builds succeeded. Windows was updated in the
  permanent installation after normal app closure, and all 31 installed files
  matched the built bundle. The desktop shortcut still targets that installation.
- The sole delivered APK is `artifacts/Planivro-Android.apk`, version name 0.1.3,
  version code 4. Both APK signatures were verified and their certificate digests
  matched before replacement. Its permissions are INTERNET and the library's
  package-local, non-exported-receiver permission; it requests no device-admin
  or installation privileges.

## Huawei installation report and limits

The owner reports a Huawei MatePad Pro 2024 asking for an owner email/password
before the APK has been installed or launched. This is outside Planivro's own
login or owner-role flow. Huawei documents separate controls for applications
installed from external sources:
https://consumer.huawei.com/en/support/content/en-us00696141/
The exact system dialog was not inspected, so its specific Huawei authentication
policy is not asserted. No device security settings were changed or bypassed.

No physical tablet is connected. Native Huawei keyboard behavior, GPU timings,
installation/update and a live two-device production exchange still need device
verification. APK signing remains the existing development setup; public-store
distribution and its release-signing workflow are separate work.
