import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/planivro_theme_tokens.dart';

class PlanningCover extends StatelessWidget {
  const PlanningCover({
    super.key,
    required this.title,
    required this.subtitle,
    this.controls,
  });
  final String title;
  final String subtitle;
  final Widget? controls;

  @override
  Widget build(BuildContext context) {
    final tokens = PlanivroThemeTokens.of(context);
    final compact = MediaQuery.sizeOf(context).width < 650;
    final inherited = Theme.of(context);
    final foreground = tokens.coverInk;
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: compact ? 16 : 20),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tokens.cover,
        border: tokens.glass
            ? Border.all(color: Colors.white.withValues(alpha: .35))
            : null,
        gradient: tokens.glass
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tokens.cover,
                  Color.lerp(tokens.cover, Colors.black, .24)!,
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.all(compact ? 16 : 28),
            child: Theme(
              data: inherited.copyWith(
                iconButtonTheme: IconButtonThemeData(
                  style: IconButton.styleFrom(foregroundColor: foreground),
                ),
                textButtonTheme: TextButtonThemeData(
                  style: TextButton.styleFrom(foregroundColor: foreground),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, bounds) {
                  final heading = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: compact ? 24 : 36,
                          height: 1.15,
                          fontWeight: FontWeight.w600,
                          color: foreground,
                        ),
                      ),
                      SizedBox(height: compact ? 6 : 10),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: foreground,
                          fontSize: compact ? 12 : 14,
                        ),
                      ),
                    ],
                  );
                  if (controls == null) return heading;
                  if (bounds.maxWidth < 780) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        heading,
                        SizedBox(height: compact ? 8 : 16),
                        controls!,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: heading),
                      const SizedBox(width: 24),
                      controls!,
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
