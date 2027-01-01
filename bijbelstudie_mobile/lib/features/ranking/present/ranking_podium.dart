import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/user_avatar.dart';
import '../domain/ranking.dart';
import 'pro_mark.dart';
import '../../../i18n/i18n.dart';

/// A plain circle: the photo, or the initials on the colour of the name.
class RankingAvatar extends StatelessWidget {
  const RankingAvatar({super.key, required this.name, this.image, required this.size});

  final String name;
  final String? image;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (image != null && image!.trim().isNotEmpty) {
      return UserAvatar(name: name, image: image, size: size);
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: UserAvatar.fillFor(name),
      ),
      child: Text(
        UserAvatar.initialsOf(name),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontFamily: AppTheme.sansFontName,
          fontSize: (size * .38).roundToDouble(),
          height: 1,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Coin per place: face, edge, underside, figure.
const _coins = [
  [Color(0xFFFBEBC0), AppTheme.straw, AppTheme.strawDark, Color(0xFF7A5208)],
  [Color(0xFFEEF1F5), Color(0xFFC3CBD6), Color(0xFF98A3B3), Color(0xFF475569)],
  [Color(0xFFF8E0CF), Color(0xFFE0A177), Color(0xFFB97545), Color(0xFF7C3F17)],
];

const _total = 1400.0;

/// The top three. The steps grow (3, 2, 1), the readers pop up on them and the
/// crown lands last.
class RankingPodium extends StatefulWidget {
  const RankingPodium({super.key, required this.top});

  final List<RankingEntry> top;

  @override
  State<RankingPodium> createState() => _RankingPodiumState();
}

class _RankingPodiumState extends State<RankingPodium>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _total.toInt()),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && !_controller.isCompleted) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _at(int delay, int duration, Curve curve) => Interval(
        delay / _total,
        (delay + duration) / _total,
        curve: curve,
      ).transform(_controller.value);

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (slot, i) in const [1, 0, 2].indexed) ...[
                  if (slot > 0) const SizedBox(width: 8),
                  Expanded(
                    child: i < widget.top.length ? _place(i) : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _place(int i) {
    final entry = widget.top[i];
    final grow = _at(const [300, 150, 0][i], 500, const Cubic(.2, .9, .3, 1));
    final pop = _at(const [550, 400, 250][i], 500, const Cubic(.3, 1.5, .5, 1));
    final coin = _coins[i];
    final side = BorderSide(color: AppTheme.rule);
    return Semantics(
      container: true,
      label: tr('ranking.ranking_podium.plaats-xp', {'i': i + 1, 'name': entry.name, 'xp': rankingPoints(entry.xp), 'heeftPro': entry.pro ? tr('ranking.ranking_podium.heeft-pro') : ''}),
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (i == 0) _crown(),
            Transform.scale(
              scale: .6 + .4 * pop,
              child: RankingAvatar(
                name: entry.name,
                image: entry.image,
                size: i == 0 ? 74 : 60,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTheme.sansFontName,
                fontSize: 14.5,
                height: 1.35,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
            // The mark is not behind the name: a long one would be cut off in
            // this column.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tr('ranking.ranking_podium.xp', {'xp': rankingPoints(entry.xp)}),
                    maxLines: 1,
                    style: AppTheme.meta.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (entry.pro) ...[
                    const SizedBox(width: 4),
                    const ProMark(raise: 3),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(1, .15 + .85 * grow, 1),
              child: Container(
                width: double.infinity,
                height: const [108.0, 84.0, 68.0][i],
                alignment: Alignment.topCenter,
                padding: const EdgeInsets.only(top: 16),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                  border: Border(top: side, left: side, right: side),
                ),
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: coin[0],
                    border: Border.all(color: coin[1], width: 3),
                    boxShadow: [BoxShadow(color: coin[2], offset: const Offset(0, 4))],
                  ),
                  child: Text(
                    '${i + 1}',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontFamily: AppTheme.sansFontName,
                      fontSize: 17,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: coin[3],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 44x32, overlapping the portrait by 5.
  Widget _crown() {
    final t = _at(850, 550, const Cubic(.3, 1.4, .5, 1));
    return SizedBox(
      width: 44,
      height: 27,
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: 32,
        maxHeight: 32,
        // Above the portrait, which is painted after it.
        child: Transform.translate(
          offset: Offset(0, -22 * (1 - t)),
          child: Transform.rotate(
            angle: -14 * math.pi / 180 * (1 - t),
            child: const CustomPaint(size: Size(44, 32), painter: _CrownPainter()),
          ),
        ),
      ),
    );
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    Paint fill(int color) => Paint()..color = Color(color);
    canvas.drawPath(
      Path()
        ..addPolygon(const [
          Offset(4, 9), Offset(13, 16), Offset(22, 3), Offset(31, 16),
          Offset(40, 9), Offset(36, 30), Offset(8, 30),
        ], true),
      fill(0xFFF4C95D),
    );
    canvas.drawPath(
      Path()
        ..addPolygon(const [
          Offset(22, 3), Offset(31, 16), Offset(40, 9), Offset(36, 30), Offset(22, 30),
        ], true),
      fill(0xFFDFAA38),
    );
    canvas.drawPath(
      Path()
        ..addPolygon(const [
          Offset(8, 25), Offset(36, 25), Offset(35.1, 30), Offset(8.9, 30),
        ], true),
      fill(0xFFC99526),
    );
    canvas.drawCircle(const Offset(4, 8), 3, fill(0xFFF4C95D));
    canvas.drawCircle(const Offset(22, 3.5), 3.5, fill(0xFFEF7C62));
    canvas.drawCircle(const Offset(40, 8), 3, fill(0xFFDFAA38));
  }

  @override
  bool shouldRepaint(_CrownPainter oldDelegate) => false;
}
