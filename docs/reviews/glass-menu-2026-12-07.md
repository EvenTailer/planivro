# Glass kanban and tablet navigation repair, 2026-12-07

Version 0.1.8+9 removes runtime blur from glass board/sidebar material. Android
previously removed per-column backdrop filters but still retained a large
ImageFiltered wallpaper; Windows retained a BackdropFilter per glass surface.
Both now display unchanged artwork, decoded at 1024px width and cached separately
from scrolling content, through translucent surfaces. There is no blur filter
in the moving board or sidebar. This removes a concrete raster/compositing cost;
it is not a measured frame-rate guarantee for the owner's hardware.

At widths >=650 the menu is a button-controlled sidebar, including portrait
tablets. It stays open after choosing a section and the same header button
closes/reopens it. At 650–899 it starts closed, and an explicit choice persists
through layout/keyboard changes. Phones retain the modal drawer. Android keeps
the existing immediate sidebar width change, avoiding a board relayout on every
animation frame; the menu glyph still animates. The sidebar can scroll when the
keyboard leaves little vertical space. Narrow planning views reserve enough
height for their wrapped controls and day headers.

Verification:

- Three regressions failed before the change: portrait tablet menu, Android
  glass filter and Windows glass filter. Evidence: `artifacts/glass-menu-before.log`.
- New interaction checks cover persistent selection/navigation, closing and
  reopening from the header, preserving horizontal board position, repeated
  board flings on Android/Windows and retention of the 14 fixture tasks. Filter
  checks establish absence of live image/backdrop filters during that flow.
- Existing note focus, formatting, task form/keyboard and sidebar-position tests
  pass. Full suite: 208 passed, 5 optional tests skipped. Analyzer and source-size
  check passed (271 handwritten files, maximum 490 lines).
- Native Flutter renders inspected at 840×1260 and 1280×840. Artwork quality was
  checked after decode, including portrait navigation and a scrolled board.
  Evidence: ignored `artifacts/review/glass-menu/`.
- Android release 0.1.8+9 built with three current AOT targets and the existing
  signer identity. Delivery APK and publication archive metadata, size/hash and
  build number were verified. Windows release and installation verification use
  the corresponding `artifacts/glass-menu-*.log` outputs and installed-file checks.
- Permanent Windows installation reports 0.1.8+9; all 32 bundle files were
  checked against the completed build, and the existing shortcut was verified.

The publication archive contains `updates/android/planivro-9.apk`, `latest.json`
and `.htaccess`. Hosting publication is still a separate owner action. No
physical tablet/emulator profiling was available: device FPS/frame timing and
the Huawei installer/password prompt remain unverified. No user databases,
credentials, drafts or outbox records were removed, and no global settings or
source artwork were changed.
