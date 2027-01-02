import 'package:flutter/material.dart';
import '../../../../i18n/content.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../premium/present/pro_access_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_widgets.dart';
import '../../../bible/present/bible_providers.dart';
import '../../../commentary/present/commentary_pane.dart';
import '../../../settings/data/reading_settings.dart';
import '../../domain/lesson_models.dart';
import '../../../../i18n/i18n.dart';

/// The Verdieping step - the uitleg, and the words behind it.
///
/// Two panes and nothing else. This step used to carry the commentary, a
/// three-way panel switcher over images, grondtekst and notes, *and* the
/// assistant, all on one scroll - a direct port of the website's two-column
/// layout that on a phone became a page nobody could find anything on. The
/// images and the book's background now have a server step of their own, notes are
/// reachable from the reader where they are written, and the assistant lives
/// behind the icon in the top bar so it is available on every step instead of
/// taking up room on this one.
///
/// The payload's `commentaryId` - resolved server-side from the enrollment,
/// then the account preference, then the default - is only the starting point.
/// Once the reader picks a source - in the lesson settings sheet, under
/// "Commentaar" - it is their choice, not the payload's, for the rest of the
/// lesson; the lesson screen holds that pick so it survives stepping away from
/// Verdieping and back. The pane itself carries no source picker or position
/// chip here, so the step is just the title, the switch and the text.
class LessonDepthStep extends ConsumerWidget {
  const LessonDepthStep({
    super.key,
    required this.lesson,
    required this.panel,
    required this.translation,
    required this.commentaryId,
    required this.onPanelChanged,
    required this.onCommentaryChanged,
  });

  final LessonPayload lesson;

  final String commentaryId;

  /// `original` for the grondtekst; anything else reads as the uitleg, which
  /// keeps the older stored values (`media`, `notes`) harmless.
  final String panel;

  final String translation;
  final ValueChanged<String> onPanelChanged;
  final ValueChanged<String> onCommentaryChanged;

  static const _commentary = 'commentary';
  static const _original = 'original';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final passage = lesson.passage;
    final settings = ref.watch(readingSettingsProvider);
    final showOriginal = !content.hasCommentaries || panel == _original;

    final location = ReaderLocation(
      versionId: translation,
      book: passage.book,
      chapter: passage.chapter,
      restored: true,
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The eyebrow sits above the title rather than beside it. On one
              // line it read as a third control in a row that already had four.
              Eyebrow(tr('study.lesson.step_depth.verdieping')),
              const SizedBox(height: 4),
              Text(
                content.hasCommentaries
                    ? tr('study.lesson.step_depth.uitleg-bij', {'reference': passage.reference})
                    : refLabel(passage.reference),
                style: AppTheme.displaySmall.copyWith(fontSize: 19),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              if (content.hasCommentaries) _PaneTabs(
                active: showOriginal ? _original : _commentary,
                onChanged: onPanelChanged,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Each pane scrolls on its own and fills the step, rather than being a
        // fixed-height box inside a longer page.
        Expanded(
          child: showOriginal
              ? OriginalTextPane(location: location)
              : CommentaryPane(
                  location: location,
                  settings: settings.copyWith(lastCommentaryId: commentaryId),
                  // The source picker and the "Je leest" chip are not drawn
                  // here: the source is chosen in the lesson settings sheet
                  // (Instellingen > Commentaar), the position chip is gone.
                  showSourceBar: false,
                  onSourceSelected: onCommentaryChanged,
                ),
        ),
      ],
    );
  }
}

/// Which half of Verdieping is on screen.
///
/// The house segmented control (`AppSegmentedControl`), stretched to the full
/// width. It used to be two bordered boxes of its own design, which - with the
/// commentary picker and the position chip under them, each drawn differently
/// again - gave the step four controls in a row that looked like four
/// unrelated buttons. One shape per job: this is the only switch on the step,
/// so it is the only thing that looks like a switch. (The commentary picker and
/// position chip have since left the step altogether.)
class _PaneTabs extends ConsumerWidget {
  const _PaneTabs({required this.active, required this.onChanged});

  final String active;
  final ValueChanged<String> onChanged;

  static final _panes = <(String, String)>[
    (LessonDepthStep._commentary, tr('study.lesson.step_depth.uitleg')),
    (LessonDepthStep._original, tr('study.lesson.step_depth.grondtekst')),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    // Said on the tab, so a free reader knows before tapping.
    final pro = ref.watch(hasProProvider);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.paperSunken,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.rule),
      ),
      child: Row(
        children: [
          for (final pane in _panes)
            Expanded(
              child: Semantics(
                button: true,
                selected: pane.$1 == active,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (pane.$1 != active) AppHaptics.selection();
                    onChanged(pane.$1);
                  },
                  child: Container(
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: pane.$1 == active
                          ? AppTheme.surface
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: pane.$1 == active
                          ? const [
                              BoxShadow(
                                color: Color(0x1F111827),
                                blurRadius: 3,
                                offset: Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                      pane.$2,
                      style: TextStyle(
                        fontFamily: AppTheme.sansFontName,
                        fontSize: 13.5,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: pane.$1 == active
                            ? AppTheme.ink
                            : AppTheme.inkMuted,
                      ),
                    ),
                        if (!pro && pane.$1 == LessonDepthStep._original) ...[
                          const SizedBox(width: 6),
                          SiteBadge.teal(tr('study.lesson.step_depth.pro')),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
