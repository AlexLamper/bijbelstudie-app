import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/bible_books.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../../learn/present/study_banner_surface.dart';
import '../../studies/data/study_models.dart';
import '../../studies/present/studies_providers.dart';
import '../data/dashboard_models.dart';
import '../data/resume_link.dart';
import '../data/resume_models.dart';
import 'resume_providers.dart';
import '../../../i18n/i18n.dart';

/// "Waar je gebleven was": the banner that says where the reader is, first on
/// the Start tab, in the look of the banner above the learning path.
///
/// Fed by the server's `resume` answer, so web and app agree on the lesson or
/// chapter. A server that predates `resume` gets [buildLocalResume] instead:
/// the most recently active unfinished study (`continueStudyProvider`), else
/// the last chapter read. Start leaves it out when there is nothing to resume.
class ContinueStudyCard extends ConsumerWidget {
  const ContinueStudyCard({
    super.key,
    this.resume,
    this.lastRead,
    this.readChapters = const {},
  });

  /// The server's answer; null from an older server.
  final DashboardResume? resume;

  /// The reader's most recent chapter, for the fallback. Null for a new account.
  final LastRead? lastRead;

  /// For the fallback chapter's progress.
  final Map<String, List<int>> readChapters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = watchResume(
      ref,
      server: resume,
      lastRead: lastRead,
      readChapters: readChapters,
    );
    final catalogue = ref.watch(curatedStudiesProvider).value ?? const <CuratedStudy>[];

    return ResumeCardView(
      item: shown.primary,
      image: resumeImageFor(shown.primary, catalogue),
      onOpen: (href) => openResumeHref(context, ref, href),
    );
  }
}

/// The photo behind a resume item: the study's own, or for a chapter the one
/// of the study of that whole book. Empty when there is none.
String resumeImageFor(ResumeItem item, List<CuratedStudy> catalogue) {
  switch (item.kind) {
    case ResumeKind.study:
      return catalogue.where((s) => s.id == item.studyId).firstOrNull?.image ??
          item.imageUrl ??
          '';
    case ResumeKind.chapter:
      final target = resumeTargetFor(item.href);
      if (target is! ResumeChapter) return '';
      final book = BibleBooks.toCanonical(target.book);
      return catalogue
              .where((s) => s.type == 'Boek' && BibleBooks.toCanonical(s.startBook) == book)
              .firstOrNull
              ?.image ??
          '';
    case ResumeKind.start || ResumeKind.other:
      return item.imageUrl ?? '';
  }
}

/// The banner itself, free of providers so it can be tested on fixed data.
///
/// The whole banner continues; "Verder" is the label on it that says so.
class ResumeCardView extends StatelessWidget {
  const ResumeCardView({
    super.key,
    required this.item,
    required this.onOpen,
    this.image = '',
  });

  final ResumeItem item;
  final String image;
  final void Function(String href) onOpen;

  @override
  Widget build(BuildContext context) {
    final target = item.kind == ResumeKind.chapter ? resumeTargetFor(item.href) : null;
    final chapter = target is ResumeChapter ? target : null;
    final title = chapter == null ? item.title : bookLabel(BibleBooks.toCanonical(chapter.book));
    // "Les 6 van 50 · Gerechtvaardigd door geloof" -> "Les 6 van 50".
    final line = chapter == null
        ? (item.subtitle?.split(' · ').first.trim() ?? '')
        : tr('dashboard.continue_study_card.hoofdstuk', {'chapter': chapter.chapter});
    final progress = item.kind == ResumeKind.study ? item.progress : null;
    void open() => onOpen(item.href);

    return Semantics(
      button: true,
      label: [tr('dashboard.continue_study_card.waar-je-gebleven-was'), title, line, tr('dashboard.continue_study_card.verder')].where((s) => s.isNotEmpty).join(', '),
      excludeSemantics: true,
      onTap: open,
      child: Pressable(
        scale: 0.985,
        child: GestureDetector(
          onTap: AppHaptics.tap(open),
          child: StudyBannerSurface(
            image: image,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr('dashboard.continue_study_card.waar-je-gebleven-was'),
                    style: AppTheme.meta.copyWith(
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFCCFBF1),
                    ),
                  ),
                  const SizedBox(height: 2),
                  // Clear of the right edge, where the photo is at its lightest.
                  Padding(
                    padding: const EdgeInsets.only(right: 36),
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.h1.copyWith(color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (line.isNotEmpty)
                                Text(
                                  line,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.bodyStrong.copyWith(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              if (progress != null && progress.total > 0) ...[
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: progress.fraction,
                                    minHeight: 8,
                                    color: Colors.white,
                                    backgroundColor: const Color(0x4DFFFFFF),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      const _Verder(),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Verder extends StatelessWidget {
  const _Verder();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.fromLTRB(18, 0, 12, 0),
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Color(0x8C063430), offset: Offset(0, 4))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr('dashboard.continue_study_card.verder'),
            style: AppTheme.buttonLabel.copyWith(color: StudyBannerSurface.fill),
          ),
          const SizedBox(width: 4),
          const LucideIcon(
            LucideIcons.chevronRight,
            size: 20,
            color: StudyBannerSurface.fill,
            strokeWidth: 2.4,
          ),
        ],
      ),
    );
  }
}
