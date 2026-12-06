# Board refinement — 2026-12-06

Starting commit: 4611af3. The owner requested wider horizontally scrollable days, initial positioning on today, a collapsible sidebar/checklist, a revised logo, better creation-menu motion and three additional themes.

## Implemented

- Board columns are 320 logical pixels on desktop; phone columns retain a readable viewport-relative width. The current week initially centers today, clamped at the ends (Sunday therefore appears at the right edge). Other weeks start at Monday. Search/new-task reveal takes precedence; ordinary rebuilds do not steal manual scrolling. Day headers remain pinned above each vertical task list.
- Desktop header has an explicit hide/show sidebar button. Content gains its full width while hidden. Narrow screens keep the existing drawer. This is window UI state, not a new persistence setting.
- Creation menu no longer opens from passive focus transferred during navigation. Pointer hover and explicit mouse/touch/keyboard activation remain supported. Section changes dismiss old menu state. Motion uses a 240ms eased fade with pixel-aligned translation and a vector rotating plus; menu text is never a raster image or scaled texture. Icons use coordinated native surfaces. Reduced motion remains supported.
- The revised Planivro mark is a resolution-independent hand-coded P/page and completion stroke, not a bitmap. The application wordmark is preserved.
- Checklist can be completely hidden/restored on each task. The compact checklist icon and completion counter remain visible while collapsed; hiding never mutates the checklist data.
- Added Naruto · Рассвет Конохи, Аниме · Навстречу океану, and Глубина стекла. All illustrated appearances now also paint behind the board. The glass theme uses translucent columns/cards, optical backdrop blur and fine highlights; native text stays above the blur. Existing ten illustrated appearances remain available.

## Verification

Full Flutter suite: 139 passed, 3 skipped (opt-in render and two live HTTP tests). The opt-in real Flutter render was then run separately: 1 passed. Final analyzer: no issues. Format: 128 files unchanged. Source-size check: 204 handwritten files pass, largest 469 lines. Fresh screenshots: ignored artifacts/board-refinement-final (desktop/tablet/phone, current-day position, normal/dark themes, thirteen image boards, hidden sidebar, collapsed checklist and menu). Rendered Naruto, anime ocean and glass source assets and the resulting app screens were visually inspected. No server/data schema changes in this increment.

Windows Release CMake configure/build/install passed in a separate `build/windows/x64/board-refinement` directory, preserving the previously opened bundle. Physical Android, OEM keyboard and device performance are not established by widget tests. Existing reminder/synchronization product limitations are unchanged. No deployment or content upload was requested.

## Generated art provenance

Built-in Imagegen, three new landscape PNG assets; existing images were not overwritten. The Naruto scene uses the character requested by the owner. Prompts:

### naruto_dawn

Asset: app/assets/themes/naruto_dawn.png

Use case: stylized-concept. Asset: high resolution wide wallpaper for a personal kanban app. Naruto Uzumaki, recognizable blond spiky hair and orange-black ninja clothes, standing at the far right on a rooftop overlooking Konoha village at sunrise, Hokage mountain in the distance. Beautiful polished anime background painting, crisp controlled linework, atmospheric depth, warm amber and orange with deep ink navy and cool mist. Calm broad landscape across center and left, character on right remains visible behind translucent UI columns, no UI, no text, no logos, no watermarks. Landscape 16:9, highest available detail.

### anime_tide

Asset: app/assets/themes/anime_tide.png

Use case: stylized-concept. Asset: high resolution wide wallpaper for a personal kanban app. Original cinematic anime sea adventure: a red scarf wearing young traveler at far right on a grassy bluff above an immense turquoise ocean, white clouds, distant floating sailing boats, a tiny seaside town, breeze and sunlight. Elegant hand-painted anime environment with exceptionally crisp shapes and layered atmospheric depth. Deep teal, azure, warm coral and ivory. Center and left calm, suitable behind translucent kanban columns. No UI, no text, no watermark. Landscape 16:9.

### glass_tide

Asset: app/assets/themes/glass_tide.png

Use case: stylized-concept. Asset: high resolution wallpaper behind translucent Liquid Glass inspired productivity UI. A sophisticated macro optical scene: broad smooth folds of frosted clear glass and translucent pale blue material, real refraction and caustics, deep midnight blue lower area, luminous icy blue and warm pearl upper edges, spacious tonal surfaces and graceful fluid depth. Physical glass, refined iPhone wallpaper feeling, tactile and carefully polished. No UI, no icons, no text, no logo, no tiny grain, no neon. Landscape 16:9, highest available detail.
