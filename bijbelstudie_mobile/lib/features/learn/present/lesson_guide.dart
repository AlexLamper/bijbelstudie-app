import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../leerpad/data/leerpad_data.dart';
import '../../leerpad/data/leerpad_index.g.dart';
import '../../leerpad/domain/leerpad_models.dart';
import '../../leerpad/present/leerpad_widgets.dart' show leerpadIcon;
import '../data/learn_models.dart';
import 'learn_ui.dart';
import 'path_art/art_for.dart';
import 'path_art/path_art_view.dart';
import 'path_view.dart' show nodeButtonLabel;
import '../../../i18n/i18n.dart';

/// Opens the guide of the lesson the path stands at: where in the book it is,
/// what to know beforehand and what it goes through.
Future<void> showLessonGuide(
  BuildContext context, {
  required LearnState state,
  required VoidCallback onStart,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  learnLayer((_) => LessonGuideScreen(state: state, onStart: onStart)),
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

    final startable =
        current != null && !(current.kind == 'chest' && current.done);
    return LearnLayer(
      foot: [
        if (startable)
          LearnButton(
            label: nodeButtonLabel(current),
            leadingWidget: current.kind == 'chest' ? null : const LearnPlay(),
            onPressed: () {
              Navigator.of(context).pop();
              onStart();
            },
          ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Center(child: ArtPicture(art, size: 132)),
          const SizedBox(height: 10),
          LearnEyebrow(state.topEyebrow, center: true),
          const SizedBox(height: 2),
          Semantics(
            header: true,
            child: Text(
              state.topTitle,
              textAlign: TextAlign.center,
              style: AppTheme.h1,
            ),
          ),
          if (outline != null) ...[
            _Heading(tr('learn.lesson_guide.waar-je-bent-in-het-boek')),
            _Outline(parts: outline.$1, current: outline.$2),
          ],
          if (journey != null) ...[
            _Heading(tr('learn.lesson_guide.dit-ga-je-leren')),
            LearnRows([
              for (final (i, scene) in journey.scenes.indexed)
                LearnRow(
                  padding: 10,
                  leading: SizedBox(
                    width: 20,
                    child: Text(
                      '${i + 1}',
                      textAlign: TextAlign.center,
                      style: AppTheme.body.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  ),
                  title: scene.title,
                  text: refLabel(scene.ref),
                ),
            ]),
          ],
          if (facts != null && facts.facts.isNotEmpty) ...[
            _Heading(tr('learn.lesson_guide.goed-om-te-weten')),
            LearnRows([
              for (final fact in facts.facts)
                LearnRow(
                  padding: 10,
                  leading: LucideIcon(
                    leerpadIcon(fact.icon),
                    size: 19,
                    color: AppTheme.inkMuted,
                  ),
                  title: fact.label,
                  text: fact.value,
                ),
            ]),
          ],
          if (lesson == null) ...[
            _Heading(tr('learn.lesson_guide.waar-je-bent')),
            LearnRows([
              LearnRow(
                padding: 10,
                leading: LucideIcon(
                  LucideIcons.bookOpen,
                  size: 19,
                  color: AppTheme.inkMuted,
                ),
                title: study.title,
                text:
                    tr('learn.lesson_guide.van-lessen-klaar', {'lessonsDone': state.lessonsDone, 'lessonCount': study.lessonCount}),
              ),
            ]),
          ],
        ],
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
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(text, style: AppTheme.h3),
  );
}

/// The book's parts under each other on one line, numbered; what lies behind
/// the reader is checked, their own part is green.
class _Outline extends StatelessWidget {
  const _Outline({required this.parts, required this.current});

  final List<LeerpadPart> parts;
  final int current;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return LearnCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
      child: Column(
        children: [
          for (final (i, part) in parts.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 20,
                    child: Column(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          margin: const EdgeInsets.symmetric(vertical: 1),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i <= current
                                ? AppTheme.lightTeal
                                : AppTheme.rule,
                          ),
                          child: i < current
                              ? const LucideIcon(
                                  LucideIcons.check,
                                  size: 11,
                                  color: Colors.white,
                                  strokeWidth: 4,
                                )
                              : Text(
                                  '${i + 1}',
                                  textScaler: TextScaler.noScaling,
                                  style: AppTheme.small.copyWith(
                                    fontSize: 11,
                                    height: 1,
                                    fontWeight: FontWeight.w700,
                                    color: i == current
                                        ? Colors.white
                                        : AppTheme.inkMuted,
                                  ),
                                ),
                        ),
                        if (i < parts.length - 1)
                          Expanded(
                            child: Container(
                              width: 2,
                              color: i < current
                                  ? AppTheme.lightTeal
                                  : AppTheme.ruleStrong,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            part.title,
                            style: AppTheme.body.copyWith(
                              fontWeight: FontWeight.w600,
                              color: i == current
                                  ? AppTheme.tealStrong
                                  : AppTheme.ink,
                            ),
                          ),
                          Text(
                            part.range.contains('-')
                                ? tr('learn.lesson_guide.hoofdstuk', {'totEn': part.range.replaceFirst('-', ' tot en met ')})
                                : tr('learn.lesson_guide.hoofdstuk-2', {'range': part.range}),
                            style: AppTheme.meta,
                          ),
                          if (i == current && part.desc.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              part.desc,
                              style: AppTheme.meta.copyWith(
                                color: AppTheme.inkSoft,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
