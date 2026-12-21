import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../learn/present/learn_ui.dart';
import '../domain/leerpad_models.dart';
import 'leerpad_widgets.dart';

enum RunMode { lesson, practice, test }

/// What a finished run reports back to the path.
class RunResult {
  const RunResult({required this.correct, required this.total});
  final int correct;
  final int total;
}

/// Plays a queue of steps: a lesson, a practice round or a test.
///
/// Understanding questions that are missed come back once at the end of the
/// queue (lessons and practice); a test never repeats and never explains.
class LessonRunner extends ConsumerStatefulWidget {
  const LessonRunner({
    super.key,
    required this.book,
    required this.chapter,
    required this.title,
    required this.steps,
    required this.mode,
  });

  final String book;
  final int chapter;
  final String title;
  final List<LeerpadStep> steps;
  final RunMode mode;

  @override
  ConsumerState<LessonRunner> createState() => _LessonRunnerState();
}

class _LessonRunnerState extends ConsumerState<LessonRunner> {
  late final List<LeerpadStep> _queue = [...widget.steps];
  final _retried = <String>{};
  final _missed = <String>{};
  var _index = 0;
  bool? _result;
  var _questions = 0;

  LeerpadStep get _step => _queue[_index];

  @override
  void initState() {
    super.initState();
    _questions = widget.steps.where((s) => s.questionId != null).length;
  }

  void _checked(bool correct) {
    final id = _step.questionId!;
    setState(() => _result = correct);
    if (!correct) {
      _missed.add(id);
      if (widget.mode != RunMode.test && _retried.add(id)) _queue.add(_step);
    }
  }

  void _next() {
    if (_index + 1 >= _queue.length) {
      Navigator.of(context).pop(
        RunResult(correct: _questions - _missed.length, total: _questions),
      );
      return;
    }
    setState(() {
      _index++;
      _result = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final step = _step;
    final isQuestion = step.questionId != null;
    final showFeedback = _result != null && widget.mode != RunMode.test;
    final canContinue = !isQuestion || _result != null;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => _confirmExit(context),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: _index / _queue.length,
                        minHeight: 10,
                        color: AppTheme.teal,
                        backgroundColor: AppTheme.rule,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LearnEyebrow(
                      widget.mode == RunMode.test
                          ? 'Tussentoets'
                          : widget.mode == RunMode.practice
                              ? 'Oefenronde'
                              : step.stage,
                    ),
                    const SizedBox(height: 10),
                    KeyedSubtree(
                      key: ValueKey('$_index-${step.hashCode}'),
                      child: _body(step),
                    ),
                    if (showFeedback) ...[
                      const SizedBox(height: 16),
                      _Feedback(step: step, correct: _result!),
                    ],
                  ],
                ),
              ),
            ),
            if (canContinue)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: LearnButton(
                  label: _index + 1 >= _queue.length ? 'Afronden' : 'Doorgaan',
                  kind: _result == false && widget.mode != RunMode.test
                      ? LearnBtnKind.bad
                      : LearnBtnKind.primary,
                  onPressed: _next,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmExit(BuildContext context) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Stoppen?'),
        content: const Text('Je voortgang in deze les gaat verloren.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Doorgaan')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Stoppen')),
        ],
      ),
    );
    if (leave == true && context.mounted) Navigator.of(context).pop();
  }

  Widget _body(LeerpadStep step) => switch (step) {
        InfoStep s => _Info(step: s),
        StoryStep s => _Story(step: s),
        PlaceStep s => _Place(step: s, book: widget.book, chapter: widget.chapter),
        MapStep s => _MapBody(step: s, book: widget.book, chapter: widget.chapter),
        OrderStep s => _Order(step: s, onChecked: _checked, locked: _result != null),
        ReadStep s => _Read(step: s),
        ChoiceStep s => _Choice(step: s, onChecked: _checked, locked: _result != null),
        MatchStep s => _Match(step: s, onChecked: _checked, locked: _result != null),
        ReflectStep s => _Reflect(step: s),
      };
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Text(text, style: AppTheme.screenTitle.copyWith(fontSize: 24, height: 1.2));
  }
}

class _Para extends StatelessWidget {
  const _Para(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Text(text, style: AppTheme.bodyLead.copyWith(height: 1.55));
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.step});
  final InfoStep step;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Title(step.title),
          const SizedBox(height: 12),
          _Para(step.body),
          for (final p in step.passages) ...[
            const SizedBox(height: 14),
            PassageView(passage: p, compact: true),
          ],
          if (step.source != null) ...[
            const SizedBox(height: 14),
            Text(step.source!, style: AppTheme.caption),
          ],
        ],
      );
}

class _Story extends StatelessWidget {
  const _Story({required this.step});
  final StoryStep step;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${step.n} van ${step.of}', style: AppTheme.groupLabel),
        const SizedBox(height: 6),
        _Title(step.title),
        const SizedBox(height: 12),
        _Para(step.body),
        const SizedBox(height: 14),
        _RefChip(step.ref),
      ],
    );
  }
}

/// Parses "Markus 1:9-11" into a passage chip; a ref it cannot parse is text.
class _RefChip extends StatelessWidget {
  const _RefChip(this.ref);
  final String ref;

  @override
  Widget build(BuildContext context) {
    final m = RegExp(r'^(.+?) (\d+):(\d+)(?:-(\d+))?').firstMatch(ref);
    if (m == null) return Text(ref, style: AppTheme.caption);
    final from = int.parse(m.group(3)!);
    return Align(
      alignment: Alignment.centerLeft,
      child: PassageChip(
        passage: LeerpadPassage(
          book: m.group(1)!,
          chapter: int.parse(m.group(2)!),
          from: from,
          to: int.tryParse(m.group(4) ?? '') ?? from,
        ),
      ),
    );
  }
}

class _Place extends StatelessWidget {
  const _Place({required this.step, required this.book, required this.chapter});
  final PlaceStep step;
  final String book;
  final int chapter;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Title(step.title),
          const SizedBox(height: 12),
          PlacePhoto(book: book, chapter: chapter, place: step.place),
          const SizedBox(height: 12),
          _Para(step.text),
          const SizedBox(height: 14),
          _RefChip(step.ref),
        ],
      );
}

class _MapBody extends StatelessWidget {
  const _MapBody({required this.step, required this.book, required this.chapter});
  final MapStep step;
  final String book;
  final int chapter;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Title(step.title),
          const SizedBox(height: 12),
          ChapterMap(book: book, chapter: chapter, step: step),
        ],
      );
}

class _Read extends StatelessWidget {
  const _Read({required this.step});
  final ReadStep step;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Title('Lees zelf'),
          const SizedBox(height: 10),
          _Para(step.wise),
          for (final p in step.passages) ...[
            const SizedBox(height: 14),
            PassageView(passage: p),
          ],
        ],
      );
}

class _Reflect extends StatelessWidget {
  const _Reflect({required this.step});
  final ReflectStep step;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Title('Even nadenken'),
          const SizedBox(height: 12),
          LearnCard(
            padding: const EdgeInsets.all(18),
            child: Text(step.q, style: AppTheme.bodyLead.copyWith(height: 1.5)),
          ),
          const SizedBox(height: 10),
          Text('Er is geen goed of fout antwoord.', style: AppTheme.caption),
        ],
      );
}

class _Feedback extends StatelessWidget {
  const _Feedback({required this.step, required this.correct});
  final LeerpadStep step;
  final bool correct;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final color = correct ? AppTheme.positive : AppTheme.destructive;
    final passage = step.answerPassage;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: correct ? AppTheme.positiveTint : AppTheme.destructiveTint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(correct ? 'Goed zo!' : 'Niet helemaal',
              style: AppTheme.bodyStrong.copyWith(color: color)),
          const SizedBox(height: 6),
          Text(step.explanation ?? '', style: AppTheme.bodyLead.copyWith(fontSize: 15)),
          if (passage != null) ...[
            const SizedBox(height: 10),
            PassageChip(passage: passage),
          ],
          if (!correct)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Deze vraag komt aan het eind nog één keer terug.',
                  style: AppTheme.caption),
            ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.text,
    required this.state,
    required this.onTap,
  });

  final String text;

  /// null = idle, 0 = selected, 1 = correct, 2 = wrong
  final int? state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final (border, bg) = switch (state) {
      0 => (AppTheme.teal, AppTheme.tealSoft),
      1 => (AppTheme.positive, AppTheme.positiveTint),
      2 => (AppTheme.destructive, AppTheme.destructiveTint),
      _ => (AppTheme.ruleStrong, AppTheme.surface),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: 2),
          ),
          child: Text(text, style: AppTheme.bodyStrong.copyWith(fontSize: 16)),
        ),
      ),
    );
  }
}

class _Choice extends StatefulWidget {
  const _Choice({required this.step, required this.onChecked, required this.locked});
  final ChoiceStep step;
  final void Function(bool) onChecked;
  final bool locked;

  @override
  State<_Choice> createState() => _ChoiceState();
}

class _ChoiceState extends State<_Choice> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final s = widget.step;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.kind.toUpperCase(), style: AppTheme.groupLabel),
        const SizedBox(height: 6),
        _Title(s.q),
        const SizedBox(height: 16),
        for (var i = 0; i < s.options.length; i++)
          _OptionTile(
            text: s.options[i],
            state: widget.locked
                ? (i == s.answer ? 1 : (i == _picked ? 2 : null))
                : (i == _picked ? 0 : null),
            onTap: widget.locked ? null : () => setState(() => _picked = i),
          ),
        if (!widget.locked)
          LearnButton(
            label: 'Controleer',
            kind: _picked == null ? LearnBtnKind.off : LearnBtnKind.primary,
            onPressed: _picked == null ? null : () => widget.onChecked(_picked == s.answer),
          ),
      ],
    );
  }
}

/// Tap the items in the order they happened.
class _Order extends StatefulWidget {
  const _Order({required this.step, required this.onChecked, required this.locked});
  final OrderStep step;
  final void Function(bool) onChecked;
  final bool locked;

  @override
  State<_Order> createState() => _OrderState();
}

class _OrderState extends State<_Order> {
  late final List<String> _pool = _shuffled(widget.step);
  final List<String> _placed = [];

  static List<String> _shuffled(OrderStep s) {
    final list = [...s.items]..shuffle(Random(s.id.hashCode));
    // Never start already in the right order.
    if (list.length > 1 && _same(list, s.items)) {
      list.add(list.removeAt(0));
    }
    return list;
  }

  static bool _same(List<String> a, List<String> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.step;
    final full = _placed.length == s.items.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Title(s.q),
        const SizedBox(height: 6),
        Text('Tik de gebeurtenissen aan in de goede volgorde.', style: AppTheme.caption),
        const SizedBox(height: 14),
        for (var i = 0; i < s.items.length; i++)
          _OptionTile(
            text: i < _placed.length ? '${i + 1}. ${_placed[i]}' : '${i + 1}.',
            state: widget.locked
                ? (_placed[i] == s.items[i] ? 1 : 2)
                : (i < _placed.length ? 0 : null),
            onTap: widget.locked || i >= _placed.length
                ? null
                : () => setState(() => _placed.removeAt(i)),
          ),
        const SizedBox(height: 6),
        if (!widget.locked)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in _pool.where((p) => !_placed.contains(p)))
                ActionChip(
                  label: Text(item),
                  onPressed: () => setState(() => _placed.add(item)),
                ),
            ],
          ),
        if (!widget.locked) ...[
          const SizedBox(height: 16),
          LearnButton(
            label: 'Controleer',
            kind: full ? LearnBtnKind.primary : LearnBtnKind.off,
            onPressed: full ? () => widget.onChecked(_same(_placed, s.items)) : null,
          ),
        ],
      ],
    );
  }
}

/// Connect each left item to its right item: tap left, then right.
class _Match extends StatefulWidget {
  const _Match({required this.step, required this.onChecked, required this.locked});
  final MatchStep step;
  final void Function(bool) onChecked;
  final bool locked;

  @override
  State<_Match> createState() => _MatchState();
}

class _MatchState extends State<_Match> {
  late final List<int> _rightOrder = _order(widget.step);
  final Map<int, int> _pairs = {}; // left index -> right (original) index
  int? _left;

  static List<int> _order(MatchStep s) {
    final list = List<int>.generate(s.pairs.length, (i) => i)..shuffle(Random(s.id.hashCode));
    return list;
  }

  void _tapRight(int right) {
    if (_left == null || widget.locked) return;
    setState(() {
      _pairs.removeWhere((_, r) => r == right);
      _pairs[_left!] = right;
      _left = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final s = widget.step;
    final full = _pairs.length == s.pairs.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Title('Welk past bij welk?'),
        const SizedBox(height: 6),
        Text('Tik links op een naam en rechts op wat erbij hoort.', style: AppTheme.caption),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  for (var i = 0; i < s.pairs.length; i++)
                    _OptionTile(
                      text: s.pairs[i].$1,
                      state: widget.locked
                          ? (_pairs[i] == i ? 1 : 2)
                          : (_left == i ? 0 : (_pairs.containsKey(i) ? 1 : null)),
                      onTap: widget.locked ? null : () => setState(() => _left = i),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                children: [
                  for (final r in _rightOrder)
                    _OptionTile(
                      text: s.pairs[r].$2,
                      state: _pairs.containsValue(r) ? (widget.locked ? null : 1) : null,
                      onTap: widget.locked ? null : () => _tapRight(r),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (!widget.locked && _pairs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              [
                for (final e in _pairs.entries) '${s.pairs[e.key].$1} - ${s.pairs[e.value].$2}',
              ].join('\n'),
              style: AppTheme.caption,
            ),
          ),
        if (!widget.locked)
          LearnButton(
            label: 'Controleer',
            kind: full ? LearnBtnKind.primary : LearnBtnKind.off,
            onPressed: full
                ? () => widget.onChecked(_pairs.entries.every((e) => e.key == e.value))
                : null,
          ),
      ],
    );
  }
}
