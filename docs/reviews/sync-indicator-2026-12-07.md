# Persistent sync status and next-device check

The owner confirmed live synchronization between Windows and the tablet works.
The header now keeps a green cloud after a successful exchange, including while
later exchanges run. A failed exchange or unresolved conflict uses red, with
the cause in its tooltip. Before the initial result it is neutral. Pending edits
are described in the tooltip and details instead of animating the header.
Clicking still opens the status/conflict dialog and explicit retry. Error state
persists during a retry until a successful result; the foreground poll and all
transport/persistence behavior are unchanged. The obsolete manual-spinner state
was removed. The version is 0.1.4+5.

The Flutter analyzer, formatting and 254-file source-size check pass. Five focused
tests pass, covering light/dark indicator colors, stability during exchange,
hovered error text, recovery, conflict UI, empty-page behavior and account-switch
lifecycle. The full suite was last run for 0.1.3 (189 passed, four skipped); it was
not rerun for this indicator-only change.

Both Release builds succeeded. The permanent Windows installation was updated
to 0.1.4+5 after normal app closure; all 31 files and the existing shortcut were
verified. The matching APK replaced `artifacts/Planivro-Android.apk`, with its
bytes verified against the build and its signing certificate unchanged. Physical
installation of this patch on the tablet remains pending.

`AGENTS.md` now retains a pending check for the next Huawei MatePad Pro 2024 APK
handoff: whether the pre-install owner email/password dialog reappears, which
system component owns it, and whether installation over the existing app retains
data. Ask for the outcome without requesting a password. Close that check only
after the owner confirms the result. It has not been tested on physical hardware
or asserted fixed by this change.
