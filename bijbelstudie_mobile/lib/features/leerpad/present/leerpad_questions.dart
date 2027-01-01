import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../../learn/present/answer_feedback.dart';
import '../../learn/present/learn_ui.dart';
import '../domain/leerpad_models.dart';
import '../../../core/ui/haptics.dart';
import 'leerpad_widgets.dart';
import '../../../i18n/i18n.dart';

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

/// The question itself with, while it is open, what to do. What kind it is
/// stands in the eyebrow the runner draws above it.
class _Question extends StatelessWidget {
  const _Question({required this.title, this.hint, this.gap = 12});

  final String title;
  final String? hint;

  /// To the answers.
  final double gap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: 4, bottom: gap),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: LesText.question),
        if (hint != null) ...[
          const SizedBox(height: 3),
          Text(hint!, style: LesText.meta),
        ],
      ],
    ),
  );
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
        label: tr('leerpad.leerpad_questions.controleer'),
        kind: onPressed == null ? LearnBtnKind.off : LearnBtnKind.primary,
        onPressed: onPressed,
      ),
    );
  }
}

/// `.tile.opt`: a card on a 3 px edge that sinks when tapped. The edge and the
/// outline share one colour, which tells what the card is now.
class _TapCard extends StatelessWidget {
  const _TapCard({
    required this.child,
    required this.border,
    required this.onTap,
    this.fill,
    this.strong = false,
    this.minHeight = 0,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.tick = true,
  });

  final Widget child;
  final Color border;
  final Color? fill;
  final bool strong;
  final VoidCallback? onTap;
  final double minHeight;
  final EdgeInsets padding;

  /// Off where the answer itself is felt and heard at once.
  final bool tick;

  @override
  Widget build(BuildContext context) {
    final duration = _dur(context, const Duration(milliseconds: 180));
    final radius = BorderRadius.circular(16);
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: border),
      duration: duration,
      builder: (_, edge, child) => PressDown(
        enabled: onTap != null,
        depth: 3,
        pressedScale: 1,
        radius: radius,
        edge: edge ?? border,
        onTap: tick ? AppHaptics.select(onTap) : onTap,
        child: child!,
      ),
      child: AnimatedContainer(
        duration: duration,
        width: double.infinity,
        constraints: BoxConstraints(minHeight: minHeight),
        // A thicker outline takes its pixel from the padding, so nothing moves.
        padding: strong ? padding - const EdgeInsets.all(1) : padding,
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: fill ?? AppTheme.surface,
          borderRadius: radius,
          border: Border.all(color: border, width: strong ? 2 : 1),
        ),
        child: child,
      ),
    );
  }
}

/// One answer to choose: a letter, the text, and after the check the verdict.
class AnswerOption extends StatelessWidget {
  const AnswerOption({
    super.key,
    required this.place,
    required this.text,
    required this.picked,
    required this.right,
    required this.checked,
    required this.onTap,
    this.minHeight = 50,
    this.tick = true,
  });

  /// Its place in the list, shown as A, B, C.
  final int place;
  final String text;
  final bool picked;

  /// Whether this is the right answer; only shown once [checked].
  final bool right;
  final bool checked;
  final VoidCallback onTap;
  final double minHeight;
  final bool tick;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final good = checked && right;
    final bad = checked && picked && !right;
    return Semantics(
      button: true,
      selected: picked,
      child: AnimatedOpacity(
        duration: _dur(context, const Duration(milliseconds: 180)),
        opacity: checked && !good && !bad ? 0.55 : 1,
        child: _TapCard(
          border: good
              ? AppTheme.positiveFill
              : bad
              ? AppTheme.danger
              : picked
              ? AppTheme.teal
              : AppTheme.rule,
          strong: picked || good,
          fill: picked && !checked ? AppTheme.tealFaint : null,
          minHeight: minHeight,
          tick: tick,
          onTap: checked ? null : onTap,
          child: Row(
            children: [
              if (good || bad)
                LesMark(right: good)
              else
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: picked ? AppTheme.teal : AppTheme.paperSunken,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    String.fromCharCode(65 + place),
                    textScaler: TextScaler.noScaling,
                    style: LesText.small.copyWith(
                      fontWeight: FontWeight.w700,
                      color: picked ? Colors.white : AppTheme.inkMuted,
                    ),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: LesText.option)),
            ],
          ),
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
        _Question(title: s.q, gap: 14),
        for (final (place, i) in _order.indexed)
          Padding(
            // The card's own edge is 3 of the 11 between two answers.
            padding: const EdgeInsets.only(bottom: 8),
            child: AnswerOption(
              place: place,
              text: s.options[i],
              picked: _picked == i,
              right: i == s.answer,
              checked: widget.locked,
              onTap: () => setState(() => _picked = i),
            ),
          ),
        if (!widget.locked)
          _CheckButton(onPressed: _picked == null ? null : _check),
      ],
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
  static const _edge = 3.0;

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

  TextStyle get _style => LesText.option.copyWith(height: 1.25);

  /// A checked answer on a small phone: the verdict panel takes half the
  /// screen, so the question itself steps back and the four cards stay in view.
  bool get _tight => widget.locked && MediaQuery.sizeOf(context).height < 740;
  double get _gap => _tight ? 5 : 7;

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
              width - 2 - _side * 2 - _circle - _space - _space - _tail,
            ),
          );
      tallest = math.max(tallest, painter.height);
      painter.dispose();
    }
    return math.max(_tight ? 44 : 51, tallest + (_tight ? 8 : 13.5));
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
            title: widget.step.q,
            hint: widget.locked
                ? null
                : tr('leerpad.leerpad_questions.tik-aan-wat-eerst-komt-dan'),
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
              height: n * (h + _edge + _gap) - _gap,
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
                      top: rows.indexOf(item) * (h + _edge + _gap),
                      height: h + _edge,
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
      label: placed ? tr('leerpad.leerpad_questions.plaats', {'slot': slot + 1}) : null,
      child: _TapCard(
        border: checked
            ? (right ? AppTheme.positiveFill : AppTheme.danger)
            : placed
            ? AppTheme.ruleStrong
            : AppTheme.rule,
        padding: const EdgeInsets.symmetric(horizontal: _side),
        onTap: widget.locked ? null : () => _tap(item),
        child: Row(
          children: [
            _number(placed ? slot : null),
            const SizedBox(width: _space),
            Expanded(child: Text(widget.step.items[item], style: _style)),
            if (placed) ...[
              const SizedBox(width: _space),
              if (!checked)
                LucideIcon(
                  LucideIcons.undo2,
                  size: 17,
                  color: AppTheme.inkMuted,
                )
              else if (right)
                const LesMark(right: true, size: _tail, icon: 14)
              else
                // Where this one belongs.
                Container(
                  width: _tail,
                  height: _tail,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.destructiveTint,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${item + 1}',
                    textScaler: TextScaler.noScaling,
                    style: LesText.small.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.danger,
                    ),
                  ),
                ),
            ],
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
      color: slot == null ? Colors.transparent : AppTheme.rule,
      border: Border.all(
        color: slot == null ? AppTheme.ruleStrong : AppTheme.rule,
        width: 1.5,
      ),
    ),
    child: slot == null
        ? null
        : Text(
            '${slot + 1}',
            textScaler: TextScaler.noScaling,
            style: LesText.small.copyWith(
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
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

  static const _pairs = [
    Color(0xFF0D9488),
    Color(0xFF6D6FD1),
    Color(0xFFC27A1A),
    Color(0xFFB45C87),
    Color(0xFF4B84C4),
  ];

  /// A pair keeps the colour of its left card.
  Color _pairColor(int left) => _pairs[left % _pairs.length];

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
    return [
      for (final e in _links.entries)
        _Line(
          from: _leftKeys[e.key],
          to: _rightKeys[e.value],
          progress: _draw[e.key]!,
          color: !widget.locked
              ? _pairColor(e.key)
              : _linkRight(e.key)
              ? AppTheme.positiveFill
              : AppTheme.lightDestructive,
        ),
      if (widget.locked)
        for (final e in _links.entries)
          if (!_linkRight(e.key))
            _Line(
              from: _leftKeys[e.key],
              to: _rightKeys[e.key],
              progress: _answers,
              color: AppTheme.positiveFill,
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
          title: tr('leerpad.leerpad_questions.wat-hoort-bij-elkaar'),
          hint: widget.locked
              ? null
              : tr('leerpad.leerpad_questions.tik-links-en-dan-rechts-op'),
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
                const SizedBox(width: 50),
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
          _CheckButton(onPressed: _links.length == _n ? _check : null),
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
          ? AppTheme.positiveFill
          : AppTheme.danger;
    } else {
      border = selected ? AppTheme.teal : AppTheme.rule;
    }
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 7),
      child: Semantics(
        button: true,
        selected: selected || link != null,
        child: KeyedSubtree(
          key: key,
          child: _TapCard(
            border: border,
            strong: selected || link != null,
            fill: selected ? AppTheme.tealFaint : null,
            minHeight: 61,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            onTap: widget.locked ? null : onTap,
            child: Text(
              text,
              style: LesText.option.copyWith(fontSize: 14.5, height: 1.3),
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
      // The middle of the face, without the 3 px edge under it.
      Offset(right ? box.size.width : 0, (box.size.height - 3) / 2),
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
      if (line.dashed) continue;
      final dot = Paint()..color = line.color;
      canvas.drawCircle(a, 5, dot);
      if (t == 1) canvas.drawCircle(b, 5, dot);
    }
  }

  @override
  bool shouldRepaint(_LinkPainter old) => true;
}
