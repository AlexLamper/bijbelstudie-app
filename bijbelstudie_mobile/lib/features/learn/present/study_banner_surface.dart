import 'package:flutter/material.dart';

import '../../../core/ui/server_image.dart';

/// The teal banner of a study: its photo on the right running out under the
/// teal, and a darker edge below, like the nodes on the path.
///
/// Shared by the banner above the path (Studie) and "Waar je gebleven was"
/// (Start), so the two are the same thing in both places. The edge is painted
/// [edge] below the box; whoever places it leaves that room.
class StudyBannerSurface extends StatelessWidget {
  const StudyBannerSurface({
    super.key,
    required this.image,
    required this.child,
  });

  /// The study's photo; empty for plain teal.
  final String image;
  final Widget child;

  static const fill = Color(0xFF0F766E);
  static const edge = 5.0;
  static const radius = 18.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(color: Color(0xFF0A4F49), offset: Offset(0, edge)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.6,
                heightFactor: 1,
                child: ServerImage(
                  imagePath: image,
                  fallback: const ColoredBox(color: fill),
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  stops: [0.42, 0.75, 1],
                  colors: [fill, Color(0x8C0F766E), Color(0x330F766E)],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// How far a study is, on the teal: a segment per lesson, or one bar for a
/// long study (a bible book), where fifty segments say nothing.
class StudyLessonBar extends StatelessWidget {
  const StudyLessonBar({super.key, required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    const current = Color(0xFF99F6E4);
    const rest = Color(0x4DFFFFFF);
    if (total > 14) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(
          value: total == 0 ? 0 : done / total,
          minHeight: 6,
          color: Colors.white,
          backgroundColor: rest,
        ),
      );
    }
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: i < done ? Colors.white : (i == done ? current : rest),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
