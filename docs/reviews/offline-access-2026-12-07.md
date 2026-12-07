# Offline account access repair, 2026-12-07

The 0.1.6+7 client separates enrolled local workspace access from authorization
to resume API requests. Previously an expired token triggered proactive refresh
on a background sync request. A network failure persisted `rotationPending`,
required sign-in and removed the workspace identity from the access gate. The
same pending marker then blocked local data after restart.

Requests now probe the server before rotating. Only a real 401 initiates the
existing serialized single-use refresh protocol. An ambiguous result still
cannot replay a possibly consumed refresh token; it requires online sign-in for
sync, while the previously enrolled account retains local access. Logout,
confirmed revocation/blocking, incomplete MFA, unreadable secure storage and
foreign-server sessions do not receive that access. Server authorization and
owner administration remain protected by the existing authenticated boundary.

Malformed profile replies also retain the cached identity for offline startup,
without persisting the returned foreign/invalid user. Network sign-in failures
now explain the need for connectivity rather than suggesting a server-address
change. The owner's exact reported server-mismatch wording has been requested;
it was not independently reproduced as a separate address-mismatch defect.

Four regressions cover expired-token offline sync, real SQLite close/reopen
with notes/draft/outbox, pending-refresh local UI access without credential
replay, explicit logout, online sign-in recovery and invalid profile replies.
Before-fix evidence is in ignored `artifacts/offline-before.log`; after-fix
checks and complete suite logs use `artifacts/offline-*.log`.

Final analysis and size checks passed. The final Flutter suite passed 201 tests
with 5 optional environment-dependent tests skipped. Android and Windows Release
packages were built. The installed Windows bundle and delivery/publication
packages are verified separately from physical tablet installation.

No production credentials, account databases, drafts or outbox records were
removed. No global network settings were changed. Offline behavior is verified
through controlled transport failures and real local persistence, not by
disconnecting the owner's physical Huawei tablet. Hosting publication and the
pending Huawei installer/password check remain owner-side verification steps.
