import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../leerpad/data/leerpad_data.dart';
import '../../leerpad/data/leerpad_index.g.dart';
import '../../leerpad/domain/leerpad_models.dart';
import '../../leerpad/present/leerpad_widgets.dart' show leerpadIcon;
import '../data/learn_models.dart';
import 'learn_ui.dart';
import 'path_art/art_for.dart';
import 'path_art/art_layout.dart';
import 'path_art/path_art_view.dart';

/// Opens the guide of the lesson the path stands at: where in the book it is,
/// what to know beforehand and what it goes through.
Future<void> showLessonGuide(
  BuildContext context, {
  required LearnState state,
  required VoidCallback onStart,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => LessonGuideScreen(state: state, onStart: onStart),
  ),
);

class LessonGuideScreen extends ConsumerWidget {
  const LessonGuideScreen({
    super.key,
    required this.state,
    required this.onStart,
  });

  final LearnState state;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final study = state.study!;
    final day = state.topDay;
    final course = leerpadIndex.containsKey(study.id)
        ? ref.watch(leerpadCourseProvider(study.id)).value
        : null;
    final lesson = day == null ? null : course?.lessons[day];
    final node = state.nodes
        .where((n) => n.kind == 'lesson' && n.day == day)
        .firstOrNull;
    final current = state.nodes
        .where((n) => n.id == state.currentId)
        .firstOrNull;
    final art = artForSubtitle(node?.subtitle ?? state.topEyebrow).names.first;

    final facts = lesson?.steps.whereType<InfoStep>().firstOrNull;
    final journey = lesson?.steps.whereType<JourneyStep>().firstOrNull;
    final outline = _outline(course, day);

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                tooltip: 'Sluiten',
                padding: const EdgeInsets.all(14),
                icon: Icon(Icons.close, size: 26, color: AppTheme.inkMuted),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                children: [
                  Center(
                    child: SizedBox.square(
                      dimension: 168,
                      child: FittedBox(
                        child: PathArtView(
                          art: PlacedArt(
                            name: art,
                            rect: Rect.zero,
                            lesson: 'guide',
                            mirrored: false,
                            awake: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  LearnEyebrow(state.topEyebrow, center: true),
                  const SizedBox(height: 4),
                  Text(
                    state.topTitle,
                    textAlign: TextAlign.center,
                    style: AppTheme.screenTitle.copyWith(
                      fontSize: 24,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Divider(height: 1, thickness: 2, color: AppTheme.rule),
                  if (outline != null) ...[
                    const _Heading('Waar je bent in het boek'),
                    _Outline(parts: outline.$1, current: outline.$2),
                  ],
                  if (journey != null) ...[
                    const _Heading('Dit ga je leren'),
                    for (final (i, scene) in journey.scenes.indexed)
                      _Line(
                        leading: Text(
                          '${i + 1}',
                          style: AppTheme.bodyStrong.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                        title: scene.title,
                        text: scene.ref,
                      ),
                  ],
                  if (facts != null && facts.facts.isNotEmpty) ...[
                    const _Heading('Goed om te weten'),
                    for (final fact in facts.facts)
                      _Line(
                        leading: Icon(
                          leerpadIcon(fact.icon),
                          size: 18,
                          color: AppTheme.inkMuted,
                        ),
                        title: fact.label,
                        text: fact.value,
                      ),
                  ],
                  if (lesson == null) ...[
                    const _Heading('Waar je bent'),
                    _Line(
                      leading: Icon(
                        Icons.menu_book_outlined,
                        size: 18,
                        color: AppTheme.inkMuted,
                      ),
                      title: study.title,
                      text:
                          '${state.lessonsDone} van ${study.lessonCount} lessen klaar',
                    ),
                  ],
                ],
              ),
            ),
            if (current != null && !(current.kind == 'chest' && current.done))
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: LearnButton(
                  label: current.button,
                  raised: true,
                  leading: Icons.play_arrow_rounded,
                  onPressed: () {
                    Navigator.of(context).pop();
                    onStart();
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The parts of the book, from the lesson that last showed them, with the
  /// one [day] falls in.
  static (List<LeerpadPart>, int)? _outline(LeerpadCourse? course, int? day) {
    if (course == null || day == null) return null;
    final days = course.lessons.keys.where((d) => d <= day).toList()..sort();
    for (final d in days.reversed) {
      final step = course.lessons[d]!.steps
          .whereType<OutlineStep>()
          .firstOrNull;
      if (step == null) continue;
      final at = step.parts.indexWhere((p) {
        final ends = p.range.split('-').map(int.tryParse).toList();
        final from = ends.first;
        final to = ends.last;
        return from != null && to != null && day >= from && day <= to;
      });
      return (step.parts, at < 0 ? step.current : at);
    }
    return null;
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(
      text,
      style: AppTheme.bodyStrong.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({required this.leading, required this.title, required this.text});

  final Widget leading;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: LearnCard(
      padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
      child: Row(
        children: [
          SizedBox(width: 26, child: Center(child: leading)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.bodyStrong.copyWith(fontSize: 15)),
                const SizedBox(height: 1),
                Text(
                  text,
                  style: AppTheme.caption.copyWith(
                    fontSize: 13,
                    height: 1.35,
                    color: AppTheme.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The book's parts under each other on one line; the reader's own is filled.
class _Outline extends StatelessWidget {
  const _Outline({required this.parts, required this.current});

  final List<LeerpadPart> parts;
  final int current;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (i, part) in parts.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 26,
                  child: Column(
                    children: [
                      Container(
                        width: i == current ? 18 : 12,
                        height: i == current ? 18 : 12,
                        margin: EdgeInsets.only(
                          top: i == current ? 2 : 5,
                          bottom: 3,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i <= current
                              ? AppTheme.teal
                              : AppTheme.ruleStrong,
                        ),
                        child: i < current
                            ? const Icon(
                                Icons.check,
                                size: 9,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      if (i < parts.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            color: i < current
                                ? AppTheme.teal
                                : AppTheme.ruleStrong,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          part.title,
                          style: AppTheme.bodyStrong.copyWith(
                            fontSize: 15,
                            color: i == current
                                ? AppTheme.tealStrong
                                : AppTheme.ink,
                          ),
                        ),
                        Text(
                          part.range.contains('-')
                              ? 'Hoofdstuk ${part.range.replaceFirst('-', ' tot en met ')}'
                              : 'Hoofdstuk ${part.range}',
                          style: AppTheme.caption.copyWith(
                            fontSize: 13,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                        if (i == current && part.desc.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              part.desc,
                              style: AppTheme.bodyMuted.copyWith(fontSize: 14),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
