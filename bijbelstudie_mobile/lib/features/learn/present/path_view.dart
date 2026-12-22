import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/sound/app_sound.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../data/learn_models.dart';
import 'learn_ui.dart';
import 'path_art/art_layout.dart';
import 'path_art/path_art_view.dart';

/// The zigzag, relative to the middle. Repeats every eight nodes.
const _wave = <double>[0, -48, -70, -40, 12, 56, 62, 30];
const _step = 86.0;

/// Room the open card takes under its node.
const _cardSpace = 150.0;
const _cardWidth = 300.0;

/// The path: the current node carries the ring, the START tag and its card; a
/// finished node opens its card on a tap, a locked one shakes and says why.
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

  @override
  State<PathView> createState() => _PathViewState();
}

class _PathViewState extends State<PathView> {
  late String? _openId = widget.currentId;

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
      if (i == currentIndex) y += 30;
      placed.add((nodes[i], _wave[i % _wave.length] - base, y));
      y += _step + (i == openIndex && !nodes[i].locked ? _cardSpace : 0);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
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
              left: 16,
              right: 16,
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
                    arc: AppTheme.teal,
                  ),
                ),
              ),
            );
            children.add(
              Positioned(
                left: centre - 60,
                width: 120,
                top: top - 84,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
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
                      'START',
                      style: AppTheme.bodyStrong.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.tealStrong,
                      ),
                    ),
                  ),
                ),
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
                    ? null
                    : () => setState(
                        () => _openId = _openId == node.id && !current
                            ? widget.currentId
                            : node.id,
                      ),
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
              top: top + 45,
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

        return SizedBox(
          width: constraints.maxWidth,
          height: y + 20,
          child: Stack(clipBehavior: Clip.none, children: children),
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
      labels[i + b * size] = b == 0 ? 'Deel $number' : 'Deel $number · vervolg';
    }
    i = end;
  }
  return labels;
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
              style: AppTheme.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.inkMuted,
              ),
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
  final VoidCallback? onTap;

  @override
  State<_Node> createState() => _NodeState();
}

class _NodeState extends State<_Node> with SingleTickerProviderStateMixin {
  static const _lockedMessage = 'Rond eerst de vorige stappen af om deze te openen';

  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );
  OverlayEntry? _toast;
  Timer? _toastTimer;

  LearnNode get node => widget.node;
  double get size => widget.size;

  @override
  void dispose() {
    _toastTimer?.cancel();
    _toast?.remove();
    _shake.dispose();
    super.dispose();
  }

  void _onLockedTap() {
    AppSound.play(AppSfx.locked);
    unawaited(HapticFeedback.heavyImpact());
    if (!MediaQuery.disableAnimationsOf(context)) _shake.forward(from: 0);
    _showMessage();
  }

  void _showMessage() {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger != null) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text(_lockedMessage),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      return;
    }
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    _toastTimer?.cancel();
    _toast?.remove();
    final bottom = MediaQuery.paddingOf(context).bottom;
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: 24,
        right: 24,
        bottom: bottom + 24,
        child: IgnorePointer(
          child: Material(
            color: const Color(0xFF111827),
            borderRadius: BorderRadius.circular(10),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text(
                _lockedMessage,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
        ),
      ),
    );
    _toast = entry;
    overlay.insert(entry);
    _toastTimer = Timer(const Duration(seconds: 2), () {
      if (_toast == entry) {
        entry.remove();
        _toast = null;
      }
    });
  }

  Widget _icon(Color color) {
    final s = (size * 0.45).roundToDouble();
    final path = switch (node.kind) {
      'practice' => LucideIcons.brain,
      'chest' => LucideIcons.chest,
      'test' => LucideIcons.crown,
      _ =>
        node.done ? null : (node.locked ? LucideIcons.lock : LucideIcons.play),
    };
    if (path == null) return Icon(Icons.check, size: s + 2, color: color);
    return LucideIcon(path, size: s, color: color);
  }

  @override
  Widget build(BuildContext context) {
    final locked = node.locked;
    final onTap = locked ? _onLockedTap : widget.onTap;
    final fill = locked ? AppTheme.rule : AppTheme.teal;
    final edge = locked ? AppTheme.ruleStrong : AppTheme.tealStrong;
    return Semantics(
      button: true,
      onTap: onTap,
      label:
          '${node.title}${locked ? ', op slot' : (node.done ? ', klaar' : '')}',
      excludeSemantics: true,
      child: Pressable(
        enabled: !locked,
        child: GestureDetector(
          onTap: locked ? onTap : AppHaptics.tap(onTap),
          child: AnimatedBuilder(
            animation: _shake,
            builder: (context, child) {
              final t = _shake.value;
              final dx = math.sin(t * math.pi * 6) * 8 * (1 - t);
              return Transform.translate(offset: Offset(dx, 0), child: child);
            },
            child: Container(
            width: size,
            height: size - 5,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.all(
                Radius.elliptical(size / 2, (size - 5) / 2),
              ),
              boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 6))],
            ),
            child: _icon(locked ? AppTheme.inkFaint : Colors.white),
          ),
          ),
        ),
      ),
    );
  }
}

/// Play for what starts, replay for what is done already. A chest is opened,
/// not played.
IconData? _startIcon(LearnNode node) => node.kind == 'chest'
    ? null
    : node.done
    ? Icons.replay_rounded
    : Icons.play_arrow_rounded;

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
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.rule),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1F111827),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                node.title,
                style: AppTheme.bodyStrong.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                node.subtitle,
                style: AppTheme.caption.copyWith(
                  fontSize: 13,
                  color: AppTheme.inkMuted,
                ),
              ),
              const SizedBox(height: 12),
              LearnButton(
                label: node.button,
                leading: _startIcon(node),
                kind: node.done ? LearnBtnKind.secondary : LearnBtnKind.primary,
                onPressed: busy || (node.kind == 'chest' && node.done)
                    ? null
                    : onStart,
              ),
            ],
          ),
        ),
        Positioned(
          left: caret - 6,
          top: -6,
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: AppTheme.surface,
                border: Border(
                  left: BorderSide(color: AppTheme.rule),
                  top: BorderSide(color: AppTheme.rule),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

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
      math.pi * 0.8,
      false,
      paint
        ..color = arc
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.track != track || old.arc != arc;
}
