import 'package:material_ui/material_ui.dart';

/// Native vector scenery complements each palette without repeating characters.
class PlanningCoverArt extends CustomPainter {
  const PlanningCoverArt(this.asset);
  final String? asset;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(size.width * .44, 0);
    final width = size.width * .56;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: .12)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final night =
        asset?.contains('star_train') == true ||
        asset?.contains('lantern_city') == true;
    final mountains =
        asset?.contains('mountains') == true ||
        asset?.contains('winter') == true ||
        asset?.contains('naruto') == true;
    for (var layer = 0; layer < 4; layer++) {
      final y = size.height * (.5 + layer * .17);
      final path = Path()..moveTo(-width * .3, y + 24);
      if (mountains) {
        path
          ..lineTo(width * .16, y - 36)
          ..lineTo(width * .30, y + 8)
          ..lineTo(width * .55, y - 64)
          ..lineTo(width * .82, y - 4)
          ..lineTo(width * 1.2, y - 80);
      } else {
        path.cubicTo(
          width * .15,
          y - 80,
          width * .50,
          y + 86,
          width * 1.15,
          y - 70,
        );
      }
      canvas.drawPath(path, paint);
      final fill = Path.from(path)
        ..lineTo(width * 1.2, size.height)
        ..lineTo(-width * .3, size.height)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..color = Colors.white.withValues(alpha: layer == 0 ? .045 : .025),
      );
    }
    if (night) {
      for (var i = 0; i < 14; i++) {
        canvas.drawCircle(
          Offset(
            width * ((i * 37 % 100) / 100),
            size.height * ((i * 13 % 54) / 100),
          ),
          i.isEven ? 1.4 : .8,
          Paint()..color = Colors.white.withValues(alpha: .38),
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PlanningCoverArt oldDelegate) =>
      oldDelegate.asset != asset;
}
