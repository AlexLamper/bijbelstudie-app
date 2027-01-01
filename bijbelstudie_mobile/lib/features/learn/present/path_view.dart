import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/sound/app_sound.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../data/learn_models.dart';
import 'learn_ui.dart';
import 'path_art/art_layout.dart';
import 'path_art/path_art_view.dart';
import '../../../core/ui/haptics.dart';
import '../../../i18n/i18n.dart';

/// The zigzag, relative to the middle. Repeats every eight nodes.
const _wave = <double>[0, -48, -70, -40, 12, 56, 62, 30];
const _step = 86.0;

/// Room the open card takes under its node.
const _cardSpace = 150.0;
const _cardWidth = 300.0;

/// Everything on the path is drawn this much smaller than it is laid out.
const _scale = .94;

/// The path: the current node carries the ring, the START tag and its card; a
/// finished node opens its card on a tap, a locked one shakes and
/// says why in a bubble of its own.
class PathView extends StatefulWidget {
  const PathView({
    super.key,
    required this.nodes,
    required this.currentId,
    required this.busy,
    required this.onStart,
    required this.currentKey,
  });

  final List<LearnNode> nodes;
  final String? currentId;
  final bool busy;
  final ValueChanged<LearnNode> onStart;

  /// Put on the current node, so the screen can scroll to it.
  final GlobalKey currentKey;

  /// Room to leave above the ring of the current node when scrolling to it: the
  /// START tag, and the section title when one stands right above it.
  static double above(bool titled) => (titled ? 88 : 56) * _scale;

  /// Whether a section starts at [id].
  static bool titled(List<LearnNode> nodes, String? id) {
    final index = nodes.indexWhere((n) => n.id == id);
    return index >= 0 && _sectionLabels(nodes).containsKey(index);
  }

  @override
  State<PathView> createState() => _PathViewState();
}

class _PathViewState extends State<PathView> {
  late String? _openId = widget.currentId;

  /// The locked node that is telling why it does not open.
  String? _lockedId;
  Timer? _lockedTimer;

  @override
  void dispose() {
    _lockedTimer?.cancel();
    super.dispose();
  }

  void _showLocked(String id) {
    _lockedTimer?.cancel();
    setState(() => _lockedId = _lockedId == id ? null : id);
    if (_lockedId != null) {
      _lockedTimer = Timer(const Duration(seconds: 4), _hideLocked);
    }
  }

  void _hideLocked() {
    _lockedTimer?.cancel();
    if (mounted && _lockedId != null) setState(() => _lockedId = null);
  }

  @override
  void didUpdateWidget(PathView old) {
    super.didUpdateWidget(old);
    if (old.currentId != widget.currentId) _openId = widget.currentId;
  }

  /// What the drawings have to stay clear of: buttons, the START tag, the open
  /// card and the section titles.
  List<Rect> _taken(
    List<(LearnNode, double, double)> placed,
    List<(String, double)> dividers,
    double width,
  ) => [
    for (final (_, y) in dividers) Rect.fromLTWH(0, y - 10, width, 20),
    for (final (node, x, y) in placed) ...[
      Rect.fromCenter(
        center: Offset(width / 2 + x, y + 2),
        width: node.id == widget.currentId ? 92 : 68,
        height: node.id == widget.currentId ? 92 : 68,
      ),
      if (node.id == widget.currentId)
        Rect.fromLTWH(width / 2 + x - 48, y - 86, 96, 40),
      if (node.id == _openId && !node.locked)
        Rect.fromLTWH(0, y + 42, width, _cardSpace),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final nodes = widget.nodes;
    final currentIndex = nodes.indexWhere((n) => n.id == widget.currentId);
    // The wave is shifted so the current node sits in the middle.
    final base = currentIndex < 0 ? 0.0 : _wave[currentIndex % _wave.length];
    final openIndex = nodes.indexWhere((n) => n.id == _openId);

    final headers = _sectionLabels(nodes);
    var y = 60.0;
    final placed = <(LearnNode, double, double)>[];
    final dividers = <(String, double)>[];
    for (var i = 0; i < nodes.length; i++) {
      final header = headers[i];
      if (header != null) {
        if (i == 0) {
          dividers.add((header, 22));
          y += 40;
        } else {
          dividers.add((header, y - 22));
          y += 44;
        }
      }
      if (i == currentIndex) y += header != null ? 40 : 30;
      placed.add((nodes[i], _wave[i % _wave.length] - base, y));
      y += _step + (i == openIndex && !nodes[i].locked ? _cardSpace : 0);
    }

    return LayoutBuilder(
      builder: (context, outer) {
        final constraints = BoxConstraints.tightFor(
          width: outer.maxWidth / _scale,
        );
        final middle = constraints.maxWidth / 2;
        final children = <Widget>[];
        Widget? card;

        final arts = placeArt(
          nodes: nodes,
          centres: [for (final (_, x, top) in placed) Offset(middle + x, top)],
          taken: _taken(placed, dividers, constraints.maxWidth),
          width: constraints.maxWidth,
          currentIndex: currentIndex,
        );
        // Under everything else.
        for (final art in arts) {
          children.add(
            Positioned.fromRect(
              key: ValueKey('art-${art.lesson}'),
              rect: art.rect,
              child: PathArtView(art: art),
            ),
          );
        }

        for (final (label, centreY) in dividers) {
          children.add(
            Positioned(
              left: 20,
              right: 20,
              top: centreY - 12,
              height: 24,
              child: _SectionDivider(label: label),
            ),
          );
        }

        for (final (node, x, top) in placed) {
          final size = node.kind == 'lesson' ? 60.0 : 52.0;
          final current = node.id == widget.currentId;
          final centre = middle + x;

          if (current) {
            children.add(
              Positioned(
                left: centre - (size + 22) / 2,
                top: top - (size + 22) / 2 + 1,
                child: CustomPaint(
                  key: widget.currentKey,
                  size: Size.square(size + 22),
                  painter: _RingPainter(
                    track: AppTheme.rule,
                    arc: AppTheme.lightTeal,
                  ),
                ),
              ),
            );
            children.add(
              Positioned(
                left: centre - 60,
                width: 120,
                top: top - 84,
                child: const Center(child: _StartTag()),
              ),
            );
          }

          children.add(
            Positioned(
              left: centre - size / 2,
              top: top - size / 2,
              child: _Node(
                node: node,
                size: size,
                onTap: node.locked
                    ? () => _showLocked(node.id)
                    : () => setState(() {
                        _lockedId = null;
                        _openId = _openId == node.id && !current
                            ? widget.currentId
                            : node.id;
                      }),
              ),
            ),
          );

          if (node.id == _openId && !node.locked) {
            final width = math.min(_cardWidth, constraints.maxWidth - 24);
            final left = (centre - width / 2).clamp(
              12.0,
              constraints.maxWidth - width - 12,
            );
            card = Positioned(
              left: left,
              width: width,
              top: top + 47,
              child: _NodeCard(
                node: node,
                caret: centre - left,
                busy: widget.busy,
                onStart: () => widget.onStart(node),
              ),
            );
          }
        }
        // Last, so nothing paints over it.
        if (card != null) children.add(card);
        for (final (node, x, top) in placed) {
          if (node.id != _lockedId || !node.locked) continue;
          final width = math.min(_cardWidth, constraints.maxWidth - 24);
          final left = (middle + x - width / 2).clamp(
            12.0,
            constraints.maxWidth - width - 12,
          );
          children.add(
            Positioned(
              key: ValueKey('locked-${node.id}'),
              left: left,
              width: width,
              top: top + 44,
              child: _LockedBubble(
                caret: middle + x - left,
                onTap: _hideLocked,
              ),
            ),
          );
        }

        return SizedBox(
          width: outer.maxWidth,
          // Room for the bubble under a locked last node.
          height: (y + 60) * _scale,
          child: FittedBox(
            alignment: Alignment.topLeft,
            clipBehavior: Clip.none,
            child: SizedBox(
              width: constraints.maxWidth,
              height: y + 60,
              child: GestureDetector(
                // A tap beside it closes the bubble.
                behavior: HitTestBehavior.translucent,
                onTap: _lockedId == null ? null : _hideLocked,
                child: Stack(clipBehavior: Clip.none, children: children),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Max lessons in one block before a long run gets a neutral split.
const _maxBlock = 5;

/// Section label per node index (null where no divider starts). A new `part`
/// starts a section ("Deel N"); a run longer than [_maxBlock] inside one part
/// is cut into even blocks labelled "Deel N · vervolg".
Map<int, String> _sectionLabels(List<LearnNode> nodes) {
  final labels = <int, String>{};
  var group = 0;
  var i = 0;
  while (i < nodes.length) {
    var end = i + 1;
    while (end < nodes.length && nodes[end].part == nodes[i].part) {
      end++;
    }
    group++;
    final number = nodes[i].part > 0 ? nodes[i].part : group;
    final count = end - i;
    final blocks = (count / _maxBlock).ceil();
    final size = (count / blocks).ceil();
    for (var b = 0; b < blocks; b++) {
      labels[i + b * size] = b == 0 ? tr('learn.path_view.deel', {'number': number}) : tr('learn.path_view.deel-vervolg', {'number': number});
    }
    i = end;
  }
  return labels;
}

/// "START" above the current node, bobbing gently.
class _StartTag extends StatefulWidget {
  const _StartTag();

  @override
  State<_StartTag> createState() => _StartTagState();
}

class _StartTagState extends State<_StartTag>
    with SingleTickerProviderStateMixin {
  late final _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _bob
        ..stop()
        ..value = 0;
    } else if (!_bob.isAnimating) {
      _bob.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AnimatedBuilder(
      animation: _bob,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, -5 * Curves.easeInOut.transform(_bob.value)),
        child: child,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.rule),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A111827),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          tr('learn.path_view.start'),
          style: AppTheme.body.copyWith(
            height: 1.4,
            fontWeight: FontWeight.w700,
            color: AppTheme.tealStrong,
          ),
        ),
      ),
    );
  }
}

/// Duolingo-style separator: a rule, a short title, a rule.
class _SectionDivider extends StatelessWidget {
  const _SectionDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final line = Expanded(child: Container(height: 2, color: AppTheme.rule));
    return Row(
      children: [
        line,
        Flexible(
          flex: 0,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.meta.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        line,
      ],
    );
  }
}

class _Node extends StatefulWidget {
  const _Node({required this.node, required this.size, required this.onTap});

  final LearnNode node;
  final double size;
  final VoidCallback onTap;

  @override
  State<_Node> createState() => _NodeState();
}

class _NodeState extends State<_Node> with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  LearnNode get node => widget.node;
  double get size => widget.size;

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _tap() {
    // Firmer than a button: a tile should be felt.
    if (node.locked) {
      AppSound.play(AppSfx.locked);
      unawaited(Haptics.heavyImpact());
      if (!MediaQuery.disableAnimationsOf(context)) _shake.forward(from: 0);
    } else {
      AppSound.play(AppSfx.tap);
      unawaited(Haptics.mediumImpact());
    }
    widget.onTap();
  }

  Widget _icon(Color color) {
    final (path, s, stroke) = switch (node.kind) {
      'practice' => (LucideIcons.brain, 23.0, 2.0),
      'chest' => (LucideIcons.chest, 24.0, 2.0),
      'test' => (LucideIcons.crown, 23.0, 2.0),
      _ when node.done => (LucideIcons.check, 29.0, 3.0),
      _ when node.locked => (LucideIcons.lock, 25.0, 2.0),
      _ => (LucideIcons.play, 27.0, 2.0),
    };
    return LucideIcon(path, size: s, color: color, strokeWidth: stroke);
  }

  @override
  Widget build(BuildContext context) {
    final locked = node.locked;
    // In the dark the locked face is a step lighter than a rule, so that its
    // darker edge still stands out from the page.
    final fill = !locked
        ? AppTheme.lightTeal
        : AppTheme.isDark
        ? const Color(0xFF454545)
        : AppTheme.rule;
    final edge = !locked
        ? AppTheme.tealEdge
        : AppTheme.isDark
        ? const Color(0xFF2D2D2D)
        : const Color(0xFFB8BABE);
    final shape = BorderRadius.all(Radius.elliptical(size / 2, (size - 5) / 2));
    return Semantics(
      button: true,
      onTap: _tap,
      label:
          '${node.title}${locked ? tr('learn.path_view.op-slot') : (node.done ? tr('learn.path_view.klaar') : '')}',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _shake,
        builder: (context, child) {
          final t = _shake.value;
          final dx = math.sin(t * math.pi * 6) * 7 * (1 - t);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: PressDown(
          edge: edge,
          radius: shape,
          pressedScale: 1,
          onTap: _tap,
          child: Container(
            width: size,
            height: size - 5,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: fill, borderRadius: shape),
            child: _icon(locked ? AppTheme.inkFaint : Colors.white),
          ),
        ),
      ),
    );
  }
}

/// Drops down under a locked node and says what opens it.
class _LockedBubble extends StatelessWidget {
  const _LockedBubble({required this.caret, required this.onTap});

  final double caret;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final fill = AppTheme.surface;
    final still = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) => TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: const Cubic(.34, 1.56, .64, 1),
        // Grows out of its own point.
        builder: (context, v, child) => Opacity(
          opacity: v.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - v)),
            child: Transform.scale(
              scale: .92 + .08 * v,
              alignment: Alignment(caret / constraints.maxWidth * 2 - 1, -1),
              child: child,
            ),
          ),
        ),
        child: Semantics(
          liveRegion: true,
          child: GestureDetector(
            onTap: onTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.rule),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.rule,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    tr('learn.path_view.rond-eerst-alle-stappen-hierboven-af'),
                    textAlign: TextAlign.center,
                    style: AppTheme.body.copyWith(
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkMuted,
                    ),
                  ),
                ),
                _Caret(at: caret, fill: fill),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The point of a card, up towards its node.
class _Caret extends StatelessWidget {
  const _Caret({required this.at, required this.fill});

  final double at;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: at - 7,
      top: -7,
      child: Transform.rotate(
        angle: math.pi / 4,
        child: Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            color: fill,
            border: Border(
              left: BorderSide(color: AppTheme.rule),
              top: BorderSide(color: AppTheme.rule),
            ),
          ),
        ),
      ),
    );
  }
}

/// Play for what starts, replay for what is done already. A chest is opened,
/// not played.
Widget? _startIcon(LearnNode node) => node.kind == 'chest'
    ? null
    : node.done
    ? LucideIcon(
        LucideIcons.rotateCcw,
        size: 16,
        color: AppTheme.ink,
        strokeWidth: 2.4,
      )
    : const LearnPlay();

class _NodeCard extends StatelessWidget {
  const _NodeCard({
    required this.node,
    required this.caret,
    required this.busy,
    required this.onStart,
  });

  final LearnNode node;
  final double caret;
  final bool busy;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final claimed = node.kind == 'chest' && node.done;
    return LearnReveal.rise(
      key: ValueKey(node.id),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.rule),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.isDark
                      ? const Color(0x73000000)
                      : const Color(0x1F111827),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(node.title, style: AppTheme.h3),
                const SizedBox(height: 2),
                Text(node.subtitle, style: AppTheme.meta),
                const SizedBox(height: 12),
                LearnButton(
                  label: nodeButtonLabel(node),
                  size: AppButtonSize.medium,
                  leadingWidget: _startIcon(node),
                  kind: claimed
                      ? LearnBtnKind.off
                      : node.done
                      ? LearnBtnKind.secondary
                      : LearnBtnKind.primary,
                  onPressed: busy || claimed ? null : onStart,
                ),
              ],
            ),
          ),
          _Caret(at: caret, fill: AppTheme.surface),
        ],
      ),
    );
  }
}

/// "Start les  +15 XP" as the server sends it, in the words of the design.
String nodeButtonLabel(LearnNode node) => node.button
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceFirst('Start de toets', 'Begin');

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.track, required this.arc});

  final Color track;
  final Color arc;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.07
      ..color = track;
    canvas.drawOval(rect.deflate(size.width * 0.05), paint);
    canvas.drawArc(
      rect.deflate(size.width * 0.05),
      -math.pi / 2,
      math.pi * 2 * 113 / 283,
      false,
      paint
        ..color = arc
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.track != track || old.arc != arc;
}
