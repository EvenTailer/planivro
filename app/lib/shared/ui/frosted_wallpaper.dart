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
    // Decode the glass artwork once; scrolling never needs a full-screen blur.
    return RepaintBoundary(
      child: Image.asset(
        asset,
        fit: BoxFit.cover,
        alignment: alignment,
        cacheWidth: glass ? 1024 : (android ? 1600 : null),
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}
