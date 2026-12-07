import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

/// Cache the static material independently of scrolling cards and drawer motion.
class FrostedWallpaper extends StatelessWidget {
  const FrostedWallpaper({
    super.key,
    required this.asset,
    required this.glass,
    this.alignment = Alignment.center,
  });

  final String asset;
  final bool glass;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final android = Theme.of(context).platform == TargetPlatform.android;
    final image = Image.asset(
      asset,
      fit: BoxFit.cover,
      alignment: alignment,
      cacheWidth: android ? 1600 : null,
      filterQuality: FilterQuality.medium,
    );
    return RepaintBoundary(
      child: android && glass
          ? ImageFiltered(
              imageFilter: ImageFilter.blur(
                sigmaX: 12,
                sigmaY: 12,
                tileMode: TileMode.clamp,
              ),
              child: image,
            )
          : image,
    );
  }
}
