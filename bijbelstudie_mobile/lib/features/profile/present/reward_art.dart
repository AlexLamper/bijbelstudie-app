import 'package:flutter/material.dart' hide Ink;

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../learn/present/path_art/art_kit.dart';
import '../../learn/present/path_art/path_art_view.dart';

/// The two halves of the streak flame, on a 24 x 24 board.
final Path flameOuter = Path()
  ..moveTo(12.5, 1.8)
  ..cubicTo(13.1, 5.7, 18.4, 8.1, 18.4, 13.9)
  ..arcToPoint(const Offset(5.6, 13.9), radius: const Radius.circular(6.4))
  ..cubicTo(5.6, 11.3, 6.9, 9.3, 8.3, 7.8)
  ..cubicTo(8.6, 9.2, 9.3, 10, 10.1, 10.4)
  ..cubicTo(10.1, 6.9, 10.7, 4.1, 12.5, 1.8)
  ..close();
final Path flameInner = Path()
  ..moveTo(12.2, 11.3)
  ..cubicTo(12.6, 13.2, 14.9, 14, 14.9, 16.5)
  ..arcToPoint(const Offset(9.1, 16.5), radius: const Radius.circular(2.9))
  ..cubicTo(9.1, 14.3, 11.3, 13.4, 12.2, 11.3)
  ..close();

/// The flame of the reading streak in its two tones, or in one at chip size.
class RewardFlame extends StatelessWidget {
  const RewardFlame({super.key, required this.size, this.plain = false});

  final double size;
  final bool plain;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _FlamePainter(plain),
  );
}

class _FlamePainter extends CustomPainter {
  const _FlamePainter(this.plain);

  final bool plain;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 24)
      ..drawPath(flameOuter, fill(const Color(0xFFEA580C)));
    if (!plain) canvas.drawPath(flameInner, fill(Ink.straw));
  }

  @override
  bool shouldRepaint(_FlamePainter old) => old.plain != plain;
}

/// The coin of a reward: gold with its drawing, or grey with a padlock while it
/// is still to be earned. Takes [size] plus 4 for the edge below it.
class RewardMedal extends StatelessWidget {
  const RewardMedal({
    super.key,
    required this.art,
    this.size = 56,
    this.artSize = 40,
    this.earned = true,
    this.still = false,
  }) : count = null;

  /// How many more there are, on a grey coin.
  const RewardMedal.more(int this.count, {super.key, this.size = 56})
    : art = '',
      artSize = 0,
      earned = false,
      still = true;

  final String art;
  final double size;
  final double artSize;
  final bool earned;
  final bool still;
  final int? count;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final dark = AppTheme.isDark;
    final (face, rim, edge) = earned
        ? dark
              ? (const Color(0xFF453C24), const Color(0xFFDFAA38), const Color(0xFF8A6A25))
              : (const Color(0xFFFBEBC0), const Color(0xFFF4C95D), const Color(0xFFDFAA38))
        : (AppTheme.paperSunkenStrong, AppTheme.rule, AppTheme.rule);
    final count = this.count;

    final coin = Container(
      width: size,
      height: size,
      margin: const EdgeInsets.only(bottom: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: face,
        border: Border.all(color: rim, width: 3),
        boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 4))],
      ),
      child: count != null
          ? Text(
              '+$count',
              style: AppTheme.meta.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.inkMuted,
              ),
            )
          : ArtPicture(
              art,
              size: artSize,
              ground: false,
              still: still,
              awake: earned,
            ),
    );
    if (earned || count != null) return coin;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        coin,
        Positioned(
          right: -4,
          bottom: 0,
          child: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.surface,
              border: Border.all(color: AppTheme.ruleStrong),
            ),
            child: LucideIcon(
              LucideIcons.lock,
              size: 14,
              color: AppTheme.inkMuted,
            ),
          ),
        ),
      ],
    );
  }
}
