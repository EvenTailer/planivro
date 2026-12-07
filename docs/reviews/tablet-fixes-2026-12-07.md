# Tablet interaction fixes and matching builds

## Implemented

- Quill's default mobile outside-touch behavior retained focus. The editor now
  explicitly unfocuses on outside touch; its formatting toolbar shares the input
  region. The title field also dismisses focus on outside touch. A keyboard-hide
  button provides an explicit action, without altering autosave or draft writes.
- Android menu tooltips are hidden while accessible labels remain available.
  Opening navigation dismisses existing tooltips and keyboard focus.
- Android glass surfaces no longer use live backdrop blur for every column.
  A shared static wallpaper applies blur once behind the board, with a separate
  cached sidebar wallpaper. Android creation-menu backdrop filtering is disabled.
  The compact drawer content has a repaint boundary. Wide Android sidebars skip
  animated width changes, avoiding repeated board layout; Windows motion remains.
- Task dialogs scroll their heading and content together, retain space above the
  floating input label and keep submit/cancel accessible above a landscape keyboard.
- Sync status shows the signed-in email, allowing comparison between devices.
  The About text describes the connected synchronization flow. Version is 0.1.2+3.
- SQLite sync migration tolerates existing sync tables/columns when an older
  client has reset the stored schema version. It preserves captured revisions,
  immutable envelopes, successor operations, drafts and cursors. Only unleased
  chain heads lacking a base revision receive the safe initial revision zero.

## Synchronization diagnosis

The owner identified the Windows launch folder as
`app/build/windows/x64/j-review/runner/Release`. Its executable was built on
2026-12-06 at 21:32, before the content-sync increment on 2026-12-07. It cannot
be used to verify that increment against the tablet. Account identities and
credentials were retained; the repair preserves personal content and pending
operations. An actual exchange between the owner's updated devices remains to be
confirmed; this is not a claim that their reported sync problem is resolved.

Native startup inspection additionally found a local database with schema
version 2 and existing sync structures. A disk regression reproduced the
`duplicate column name: base_revision` failure. The migration is now repeatable;
two recovery scenarios also cover older-client writes with missing base revisions.
Three consistent SQLite backups were made under ignored
`artifacts/private-backups/2026-12-07-before-sync-migration-repair` before native
upgrade. Private databases are excluded from the release folder.

## Verification

- Flutter analyzer: no issues.
- Final full Flutter suite after the migration repair: 182 passed, four skipped,
  no failures. Focused migration, sync persistence and draft checks: 13 passed.
- New tablet checks cover outside-touch dismissal, keyboard hide, formatting
  focus, saved note text, menu tooltip suppression, stable board geometry during
  drawer opening, absence of enabled Android backdrop filters, and landscape
  task entry/cancel with a preserved draft.
- Real Flutter renders inspected at 840x1260 and 1280x840, with keyboard insets
  and Manrope/Material fonts. Images are in ignored `artifacts/tablet-fixes`.
- Existing menu tests now find the stable button key rather than relying on a
  touch tooltip. Two earlier board test failures were corrected: the all-days
  check explicitly navigates to the weekend; the position check records the
  settled offset after lazy slivers refine the estimated scroll extent.
- Source-size check passes for 247 handwritten files; largest file is 498 lines.
- Windows and Android Release packages built successfully as 0.1.2+3. Native
  Windows startup after the migration repair reopened the existing workspace
  and exposed the cloud action. The owner stopped Computer Use with Escape
  before the final sync-status inspection; no two-device success is claimed.
- One Windows bundle is installed at `%LOCALAPPDATA%\Programs\Planivro`, with
  all 32 files checked against the built bundle and a verified desktop shortcut.
  One matching APK remains at `artifacts/Planivro-Android.apk`; its package is
  `com.eventailer.planivro`, version 0.1.2, version code 3. The 24 temporary
  Windows build directories and duplicate delivery packages were removed after
  verification, reclaiming approximately 2.1 GiB.

## Limits

No Android device is attached to ADB. Android GPU frame times, native keyboard
behavior, installation/update, and the owner's two-device production exchange
still require verification on the tablet. Real PHP/MySQL two-device integration
was verified in the preceding sync increment, not rerun during this UI change.
Android still uses the project's existing development signing key;
these are verification builds, not a completed distribution/signing workflow.
