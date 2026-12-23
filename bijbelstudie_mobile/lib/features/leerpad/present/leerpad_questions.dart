import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/pressable.dart';
import '../../learn/present/answer_feedback.dart';
import '../../learn/present/learn_ui.dart';
import '../domain/leerpad_models.dart';
import '../../../core/ui/haptics.dart';

/// The graded steps of a lesson: choose, put in order, connect. Each view owns
/// its picks and reports once, on "Controleer"; after that the runner passes `locked: true`.

const _move = Duration(milliseconds: 320);
const _curve = Curves.easeOutCubic;

Duration _dur(BuildContext context, Duration d) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

/// Indices `0..n-1` in a fixed, per-question order that is never the original.
List<int> _shuffledIndices(int n, String seed) {
  final list = List<int>.generate(n, (i) => i)
    ..shuffle(math.Random(seed.hashCode));
  if (n > 1 && Iterable<int>.generate(n).every((i) => list[i] == i)) {
    list.add(list.removeAt(0));
  }
  return list;
}

class _Question extends StatelessWidget {
  const _Question({
    required this.eyebrow,
    required this.title,
    this.hint,
    this.compact = false,
  });

  final String eyebrow;
  final String title;
  final String? hint;

  /// Smaller type and gaps, for a question that needs the height itself.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LearnEyebrow(eyebrow, color: AppTheme.inkMuted),
        SizedBox(height: compact ? 4 : 6),
        Text(
          title,
          style: AppTheme.screenTitle.copyWith(
            fontSize: compact ? 19 : 22,
            height: 1.25,
          ),
        ),
        if (hint != null) ...[
          SizedBox(height: compact ? 4 : 6),
          Text(hint!, style: AppTheme.bodyMuted),
        ],
        SizedBox(height: compact ? 12 : 18),
      ],
    );
  }
}

class _CheckButton extends StatelessWidget {
  const _CheckButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final slot = CheckSlot.maybeOf(context);
    if (slot != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) slot.value = onPressed;
      });
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: LearnButton(
        label: 'Controleer',
        kind: onPressed == null ? LearnBtnKind.off : LearnBtnKind.primary,
        onPressed: onPressed,
      ),
    );
  }
}

/// The small round mark that carries the verdict colour, so cards can stay
/// quiet.
class _Mark extends StatelessWidget {
  const _Mark({required this.icon, required this.color});

  final IconData icon;
  final Color color;
  static const size = 24.0;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Icon(icon, size: size * 0.62, color: Colors.white),
  );
}

class _TapCard extends StatelessWidget {
  const _TapCard({
    required this.child,
    required this.border,
    required this.onTap,
    this.fill,
    this.strong = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  });

  final Widget child;
  final Color border;
  final Color? fill;
  final bool strong;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      enabled: onTap != null,
      scale: 0.98,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: AppHaptics.select(onTap),
        child: AnimatedContainer(
          duration: _dur(context, const Duration(milliseconds: 180)),
          width: double.infinity,
          padding: padding,
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: fill ?? AppTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: strong ? 2 : 1.5),
          ),
          child: child,
        ),
      ),
    );
  }
}

// ── Choose ────────────────────────────────────────────────────────────────

class ChoiceView extends StatefulWidget {
  const ChoiceView({
    super.key,
    required this.step,
    required this.locked,
    required this.onChecked,
    this.onPicked,
  });

  final ChoiceStep step;
  final bool locked;
  final ValueChanged<bool> onChecked;

  /// The reader's answer in words, for a report about the question.
  final ValueChanged<String>? onPicked;

  @override
  State<ChoiceView> createState() => _ChoiceViewState();
}

class _ChoiceViewState extends State<ChoiceView> {
  /// The data always lists the right answer first, so the order shown is not
  /// the order stored. True/false keeps its natural order.
  late final List<int> _order = _isTrueFalse(widget.step.options)
      ? const [0, 1]
      : _shuffledIndices(widget.step.options.length, widget.step.id);
  int? _picked;

  static bool _isTrueFalse(List<String> o) =>
      o.length == 2 && o[0] == 'Waar' && o[1] == 'Onwaar';

  void _check() {
    final ok = _picked == widget.step.answer;
    widget.onPicked?.call(widget.step.options[_picked!]);
    widget.onChecked(ok);
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final s = widget.step;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Question(eyebrow: s.kind, title: s.q),
        for (final (place, i) in _order.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _option(place, i),
          ),
        if (!widget.locked)
          _CheckButton(onPressed: _picked == null ? null : _check),
      ],
    );
  }

  Widget _option(int place, int i) {
    final picked = _picked == i;
    final right = widget.locked && i == widget.step.answer;
    final wrong = widget.locked && picked && !right;
    final dim = widget.locked && !right && !wrong;
    final border = right
        ? AppTheme.positive
        : wrong
        ? AppTheme.destructive.withValues(alpha: 0.55)
        : picked
        ? AppTheme.teal
        : AppTheme.rule;
    return Semantics(
      button: true,
      selected: picked,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: dim ? 0.55 : 1,
        child: _TapCard(
          border: border,
          strong: picked || right,
          fill: picked && !widget.locked ? AppTheme.tealWash : null,
          onTap: widget.locked ? null : () => setState(() => _picked = i),
          child: Row(
            children: [
              if (right)
                _Mark(icon: Icons.check_rounded, color: AppTheme.positive)
              else if (wrong)
                _Mark(icon: Icons.close_rounded, color: AppTheme.destructive)
              else
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: picked ? AppTheme.teal : AppTheme.paperSunken,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    String.fromCharCode(65 + place),
                    style: AppTheme.caption.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: picked ? Colors.white : AppTheme.inkMuted,
                    ),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.step.options[i],
                  style: AppTheme.bodyStrong.copyWith(
                    fontSize: 16,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Put in order ──────────────────────────────────────────────────────────

/// One list that sorts itself: a tapped card takes the next number and glides
/// up behind the cards already numbered. Another tap lets it go again. No empty
/// slots next to a pool, so the whole question fits one phone screen.
class OrderView extends StatefulWidget {
  const OrderView({
    super.key,
    required this.step,
    required this.locked,
    required this.onChecked,
    this.onPicked,
  });

  final OrderStep step;
  final bool locked;
  final ValueChanged<bool> onChecked;

  /// The reader's answer in words, for a report about the question.
  final ValueChanged<String>? onPicked;

  @override
  State<OrderView> createState() => _OrderViewState();
}

class _OrderViewState extends State<OrderView> {
  static const _side = 12.0;
  static const _circle = 26.0;
  static const _space = 12.0;
  static const _tail = 24.0;

  late final List<int> _pool = _shuffledIndices(
    widget.step.items.length,
    widget.step.id,
  );
  final List<int> _placed = [];

  void _tap(int item) => setState(() {
    if (!_placed.remove(item)) _placed.add(item);
  });

  void _check() {
    final ok = Iterable<int>.generate(
      _placed.length,
    ).every((i) => widget.step.items[_placed[i]] == widget.step.items[i]);
    widget.onPicked?.call(
      _placed.map((i) => widget.step.items[i]).join(' > '),
    );
    widget.onChecked(ok);
  }

  TextStyle get _style =>
      AppTheme.bodyStrong.copyWith(fontSize: 15, height: 1.25);

  /// A checked answer on a small phone: the verdict panel takes half the
  /// screen, so the question itself steps back and the four cards stay in view.
  bool get _tight => widget.locked && MediaQuery.sizeOf(context).height < 740;
  double get _gap => _tight ? 6 : 8;

  /// One height for every card, so a card can travel without reflowing.
  double _cardHeight(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = DefaultTextStyle.of(context).style.merge(_style);
    var tallest = 0.0;
    for (final item in widget.step.items) {
      final painter =
          TextPainter(
            text: TextSpan(text: item, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout(
            maxWidth: math.max(
              40,
              // The card's border, padding, number and mark.
              width - 4 - _side * 2 - _circle - _space - 8 - _tail,
            ),
          );
      tallest = math.max(tallest, painter.height);
      painter.dispose();
    }
    return math.max(_tight ? 44 : 46, tallest + (_tight ? 10 : 18));
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final n = widget.step.items.length;
    final duration = _dur(context, _move);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!_tight)
          _Question(
            eyebrow: 'Volgorde',
            title: widget.step.q,
            hint: widget.locked
                ? null
                : 'Tik aan wat eerst komt, dan wat volgt.',
            compact: true,
          ),
        LayoutBuilder(
          builder: (context, box) {
            final h = _cardHeight(context, box.maxWidth);
            final rows = [
              ..._placed,
              for (final i in _pool)
                if (!_placed.contains(i)) i,
            ];
            return SizedBox(
              height: n * (h + _gap) - _gap,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final item in _pool)
                    AnimatedPositioned(
                      key: ValueKey(item),
                      duration: duration,
                      curve: _curve,
                      left: 0,
                      right: 0,
                      top: rows.indexOf(item) * (h + _gap),
                      height: h,
                      child: _card(item),
                    ),
                ],
              ),
            );
          },
        ),
        if (!widget.locked)
          _CheckButton(onPressed: _placed.length == n ? _check : null),
      ],
    );
  }

  bool _isRight(int slot) =>
      widget.step.items[_placed[slot]] == widget.step.items[slot];

  Widget _card(int item) {
    final slot = _placed.indexOf(item);
    final placed = slot >= 0;
    final checked = widget.locked && placed;
    final right = checked && _isRight(slot);
    return Semantics(
      button: true,
      selected: placed,
      label: placed ? 'Plaats ${slot + 1}' : null,
      child: _TapCard(
        border: checked
            ? (right
                  ? AppTheme.positive
                  : AppTheme.destructive.withValues(alpha: 0.55))
            : placed
            ? AppTheme.inkFaint
            : AppTheme.rule,
        padding: const EdgeInsets.symmetric(horizontal: _side),
        onTap: widget.locked ? null : () => _tap(item),
        child: Row(
          children: [
            _number(placed ? slot : null),
            const SizedBox(width: _space),
            Expanded(child: Text(widget.step.items[item], style: _style)),
            const SizedBox(width: 8),
            SizedBox(
              width: _tail,
              child: !checked
                  ? (placed
                        ? Icon(
                            Icons.undo_rounded,
                            size: 18,
                            color: AppTheme.inkFaint,
                          )
                        : null)
                  : right
                  ? _Mark(icon: Icons.check_rounded, color: AppTheme.positive)
                  // Where this one belongs.
                  : Container(
                      height: _tail,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppTheme.destructiveTint,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${item + 1}',
                        textScaler: TextScaler.noScaling,
                        style: AppTheme.caption.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.destructive,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// Always grey: the number only counts, the verdict is in the mark. An open
  /// ring is a card still to be numbered.
  Widget _number(int? slot) => AnimatedContainer(
    duration: _dur(context, const Duration(milliseconds: 200)),
    width: _circle,
    height: _circle,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: slot == null ? Colors.transparent : AppTheme.paperSunkenStrong,
      border: Border.all(
        color: slot == null ? AppTheme.ruleStrong : AppTheme.paperSunkenStrong,
        width: 1.5,
      ),
    ),
    child: slot == null
        ? null
        : Text(
            '${slot + 1}',
            textScaler: TextScaler.noScaling,
            style: AppTheme.bodyStrong.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.inkMuted,
            ),
          ),
  );
}

// ── Connect ───────────────────────────────────────────────────────────────

/// Two columns joined by drawn lines: tap a card, then the one it belongs to.
class MatchView extends StatefulWidget {
  const MatchView({
    super.key,
    required this.step,
    required this.locked,
    required this.onChecked,
    this.onPicked,
  });

  final MatchStep step;
  final bool locked;
  final ValueChanged<bool> onChecked;

  /// The reader's answer in words, for a report about the question.
  final ValueChanged<String>? onPicked;

  @override
  State<MatchView> createState() => _MatchViewState();
}

class _MatchViewState extends State<MatchView> with TickerProviderStateMixin {
  late final int _n = widget.step.pairs.length;
  late final List<int> _rightOrder = _shuffledIndices(_n, widget.step.id);
  final _board = GlobalKey();
  late final _leftKeys = List.generate(_n, (_) => GlobalKey());
  late final _rightKeys = List.generate(_n, (_) => GlobalKey());

  /// Left index to right index; both index into the pairs.
  final Map<int, int> _links = {};
  final Map<int, AnimationController> _draw = {};
  late final AnimationController _answers = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );
  int? _left;
  int? _right;

  @override
  void dispose() {
    for (final c in _draw.values) {
      c.dispose();
    }
    _answers.dispose();
    super.dispose();
  }

  static const _lightPairs = [
    Color(0xFF0D9488),
    Color(0xFF6D6FD1),
    Color(0xFFC27A1A),
    Color(0xFFB45C87),
    Color(0xFF4B84C4),
  ];
  static const _darkPairs = [
    Color(0xFF2DD4BF),
    Color(0xFFA5A7F3),
    Color(0xFFE8B563),
    Color(0xFFE29BBE),
    Color(0xFF8DB9EA),
  ];

  /// A pair keeps the colour of its left card.
  Color _pairColor(int left) {
    final dark = AppTheme.isDark;
    return (dark ? _darkPairs : _lightPairs)[left % _lightPairs.length];
  }

  int? _leftOf(int right) {
    for (final e in _links.entries) {
      if (e.value == right) return e.key;
    }
    return null;
  }

  void _unlink(int left) {
    _links.remove(left);
    _draw.remove(left)?.dispose();
  }

  void _tapLeft(int i) => setState(() {
    if (_links.containsKey(i)) {
      _unlink(i);
      _left = null;
      return;
    }
    _left = _left == i ? null : i;
    _tryLink();
  });

  void _tapRight(int i) => setState(() {
    final left = _leftOf(i);
    if (left != null) {
      _unlink(left);
      _right = null;
      return;
    }
    _right = _right == i ? null : i;
    _tryLink();
  });

  void _tryLink() {
    final l = _left, r = _right;
    if (l == null || r == null) return;
    _links[l] = r;
    _left = null;
    _right = null;
    _draw[l] = AnimationController(
      vsync: this,
      duration: _dur(context, const Duration(milliseconds: 340)),
    )..forward();
    unawaited(Haptics.lightImpact());
  }

  bool _linkRight(int left) =>
      widget.step.pairs[_links[left]!].$2 == widget.step.pairs[left].$2;

  void _check() {
    final ok = _links.keys.every(_linkRight);
    widget.onPicked?.call(
      _links.entries
          .map(
            (e) =>
                '${widget.step.pairs[e.key].$1} = ${widget.step.pairs[e.value].$2}',
          )
          .join('; '),
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      _answers.value = 1;
    } else {
      _answers.forward();
    }
    widget.onChecked(ok);
  }

  List<_Line> _lines() {
    final wrongColor = AppTheme.destructive.withValues(alpha: 0.45);
    return [
      for (final e in _links.entries)
        _Line(
          from: _leftKeys[e.key],
          to: _rightKeys[e.value],
          progress: _draw[e.key]!,
          color: !widget.locked
              ? _pairColor(e.key)
              : _linkRight(e.key)
              ? AppTheme.positive
              : wrongColor,
        ),
      if (widget.locked)
        for (final e in _links.entries)
          if (!_linkRight(e.key))
            _Line(
              from: _leftKeys[e.key],
              to: _rightKeys[e.key],
              progress: _answers,
              color: AppTheme.positive,
              dashed: true,
            ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final pairs = widget.step.pairs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Question(
          eyebrow: 'Koppelen',
          title: 'Wat hoort bij elkaar?',
          hint: widget.locked
              ? null
              : 'Tik links en dan rechts op wat erbij hoort.',
        ),
        Stack(
          key: _board,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 0; i < _n; i++)
                        _card(
                          key: _leftKeys[i],
                          text: pairs[i].$1,
                          last: i == _n - 1,
                          selected: _left == i,
                          link: _links.containsKey(i) ? i : null,
                          onTap: () => _tapLeft(i),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 52),
                Expanded(
                  child: Column(
                    children: [
                      for (final (row, r) in _rightOrder.indexed)
                        _card(
                          key: _rightKeys[r],
                          text: pairs[r].$2,
                          last: row == _n - 1,
                          selected: _right == r,
                          link: _leftOf(r),
                          onTap: () => _tapRight(r),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _LinkPainter(board: _board, lines: _lines()),
                ),
              ),
            ),
          ],
        ),
        if (!widget.locked)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _CheckButton(onPressed: _links.length == _n ? _check : null),
          ),
      ],
    );
  }

  Widget _card({
    required Key key,
    required String text,
    required bool last,
    required bool selected,
    required int? link,
    required VoidCallback onTap,
  }) {
    final Color border;
    if (link != null) {
      border = !widget.locked
          ? _pairColor(link)
          : _linkRight(link)
          ? AppTheme.positive
          : AppTheme.destructive.withValues(alpha: 0.45);
    } else {
      border = selected ? AppTheme.teal : AppTheme.ruleStrong;
    }
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: Semantics(
        button: true,
        selected: selected || link != null,
        child: ConstrainedBox(
          key: key,
          constraints: const BoxConstraints(minHeight: 64),
          child: _TapCard(
            border: border,
            strong: selected || link != null,
            fill: selected
                ? AppTheme.tealWash
                : link != null && !widget.locked
                ? Color.alphaBlend(
                    _pairColor(link).withValues(alpha: 0.08),
                    AppTheme.surface,
                  )
                : null,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
            onTap: widget.locked ? null : onTap,
            child: Text(
              text,
              style: AppTheme.bodyStrong.copyWith(fontSize: 15, height: 1.3),
            ),
          ),
        ),
      ),
    );
  }
}

class _Line {
  const _Line({
    required this.from,
    required this.to,
    required this.progress,
    required this.color,
    this.dashed = false,
  });

  final GlobalKey from;
  final GlobalKey to;
  final Animation<double> progress;
  final Color color;
  final bool dashed;
}

/// Reads the cards' real boxes while painting, when layout is final, so lines
/// stay attached whatever height the text gives a card.
class _LinkPainter extends CustomPainter {
  _LinkPainter({required this.board, required this.lines})
    : super(repaint: Listenable.merge([for (final l in lines) l.progress]));

  final GlobalKey board;
  final List<_Line> lines;

  Offset? _edge(GlobalKey key, {required bool right}) {
    final origin = board.currentContext?.findRenderObject();
    final box = key.currentContext?.findRenderObject();
    if (origin is! RenderBox || box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(
      Offset(right ? box.size.width : 0, box.size.height / 2),
      ancestor: origin,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final line in lines) {
      final a = _edge(line.from, right: true);
      final b = _edge(line.to, right: false);
      final t = Curves.easeInOut.transform(line.progress.value);
      if (a == null || b == null || t == 0) continue;
      final bend = (b.dx - a.dx) * 0.55;
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx + bend, a.dy, b.dx - bend, b.dy, b.dx, b.dy);
      final stroke = Paint()
        ..color = line.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = line.dashed ? 2.5 : 3.5
        ..strokeCap = StrokeCap.round;
      for (final PathMetric m in path.computeMetrics()) {
        final end = m.length * t;
        if (line.dashed) {
          for (var d = 0.0; d < end; d += 9) {
            canvas.drawPath(m.extractPath(d, math.min(d + 4, end)), stroke);
          }
        } else {
          canvas.drawPath(m.extractPath(0, end), stroke);
        }
      }
      final dot = Paint()..color = line.color.withValues(alpha: 1);
      canvas.drawCircle(a, 5, dot);
      if (t == 1) canvas.drawCircle(b, 5, dot);
    }
  }

  @override
  bool shouldRepaint(_LinkPainter old) => true;
}
