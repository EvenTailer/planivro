import 'package:material_ui/material_ui.dart';

/// Crisp, resolution-independent pages forming a P and a completion stroke.
class PlanivroBrand extends StatelessWidget {
  const PlanivroBrand({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: BorderRadius.circular(13),
          ),
          child: CustomPaint(painter: _PlanivroMark(colors.onPrimary)),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            'Planivro',
            maxLines: 1,
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w600,
              letterSpacing: -.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _PlanivroMark extends CustomPainter {
  const _PlanivroMark(this.ink);
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(4, 20)
      ..lineTo(4, 4)
      ..lineTo(12, 4)
      ..cubicTo(20, 4, 20, 13, 12, 13)
      ..lineTo(9, 13);
    canvas.drawPath(path, paint);
    canvas.drawPath(
      Path()
        ..moveTo(11, 19)
        ..lineTo(14, 22)
        ..lineTo(22, 14),
      paint,
    );
  }

  @override
  bool shouldRepaint(_PlanivroMark oldDelegate) => ink != oldDelegate.ink;
}
