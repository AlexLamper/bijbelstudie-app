import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/bible_books.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/server_image.dart';
import '../../studies/data/study_models.dart';
import '../../studies/present/studies_providers.dart';
import '../../studies/present/study_banner.dart';
import '../data/dashboard_models.dart';
import '../data/resume_link.dart';
import '../data/resume_models.dart';
import 'resume_providers.dart';

/// "Waar je gebleven was": the one small card that says where the reader is,
/// first on the Start tab.
///
/// Fed by the server's `resume` answer, so web and app agree on the lesson or
/// chapter. A server that predates `resume` gets [buildLocalResume] instead:
/// the most recently active unfinished study (`continueStudyProvider`), else
/// the last chapter read, else the start prompt.
class ContinueStudyCard extends ConsumerWidget {
  const ContinueStudyCard({
    super.key,
    this.resume,
    this.lastRead,
    this.readChapters = const {},
    this.onOpen,
    this.compact = false,
    this.flat = false,
  });

  /// The server's answer; null from an older server.
  final DashboardResume? resume;

  /// The reader's most recent chapter, for the fallback. Null for a new account.
  final LastRead? lastRead;

  /// For the fallback chapter's "12 van 50 hoofdstukken".
  final Map<String, List<int>> readChapters;

  /// Overrides navigation (tests). Defaults to [openResumeHref].
  final void Function(String href)? onOpen;

  /// The Start tab's one-row variant (design 28b), so the tekst van de dag
  /// stays in view. Elsewhere the card keeps its original two-part shape.
  final bool compact;

  /// Compact without its own card: the row sits inside Start's one progress
  /// card (start_progress_strip.dart), above the dagdoel and the niveau.
  final bool flat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = watchResume(
      ref,
      server: resume,
      lastRead: lastRead,
      readChapters: readChapters,
    );
    final catalogue = ref.watch(curatedStudiesProvider).value ?? const <CuratedStudy>[];

    Widget? coverFor(ResumeItem item) {
      if (item.kind != ResumeKind.study) return null;
      for (final study in catalogue) {
        if (study.id == item.studyId) return StudyBanner(study: study);
      }
      final url = item.imageUrl;
      if (url == null) return null;
      return ServerImage(imagePath: url, fallback: const _PaintedCover());
    }

    return ResumeCardView(
      resume: shown,
      cover: coverFor(shown.primary),
      compact: compact,
      flat: flat,
      onOpen: onOpen ?? (href) => openResumeHref(context, ref, href),
    );
  }
}

/// Hands the Start strip's dagdoel ring to the flat resume row, so the row can
/// lay out text | ring | chevron with a tap region each.
class FlatResumeTrailing extends InheritedWidget {
  const FlatResumeTrailing({super.key, required this.trailing, required super.child});

  final Widget trailing;

  static Widget? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FlatResumeTrailing>()?.trailing;

  @override
  bool updateShouldNotify(FlatResumeTrailing old) => old.trailing != trailing;
}

/// The card itself, free of providers so it can be tested on fixed data.
///
/// Deliberately the original compact card: a 56px cover (or icon chip), the
/// "Waar je gebleven was" eyebrow, a title and one muted line, a thin lesson
/// bar for a study, and the whole card tappable. No step bar, schedule chip,
/// "Vandaag gedaan" line or list of other studies - the owner wants this card
/// minimal. The data is the server's `resume.primary`, so web and app agree on
/// which lesson or chapter it names.
class ResumeCardView extends StatelessWidget {
  const ResumeCardView({
    super.key,
    required this.resume,
    required this.onOpen,
    this.cover,
    this.compact = false,
    this.flat = false,
  });

  final DashboardResume resume;
  final void Function(String href) onOpen;

  /// The study's banner, square-cropped. Null for chapters and starts.
  final Widget? cover;

  /// See [ContinueStudyCard.compact]: one row, with "Verder" as a pill.
  final bool compact;

  /// See [ContinueStudyCard.flat]: just the eyebrow and one title line, no
  /// card, icon, sub-line or "Verder" pill; Start's strip supplies the rest.
  final bool flat;

  /// Where the start state opens: the first chapter of the start book, as the
  /// card always did for a reader without progress.
  static final String startHref = Uri(
    path: '/lezen',
    queryParameters: {
      'book': BibleBooks.startBook,
      'chapter': '1',
      'version': 'statenvertaling',
    },
  ).toString();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final item = resume.primary;
    if (compact) return _compact(context, item);
    switch (item.kind) {
      case ResumeKind.study:
        return _study(context, item);
      case ResumeKind.chapter:
        final target = resumeTargetFor(item.href);
        final chapter = target is ResumeChapter ? target : null;
        return _row(
          context,
          icon: Icons.menu_book_outlined,
          eyebrow: 'Waar je gebleven was',
          title: chapter == null ? item.title : BibleBooks.toCanonical(chapter.book),
          line: chapter == null
              ? (item.subtitle ?? '')
              : chapter.version == null
              ? 'Hoofdstuk ${chapter.chapter}'
              : 'Hoofdstuk ${chapter.chapter} · ${chapter.version}',
          onTap: () => onOpen(item.href),
        );
      case ResumeKind.start:
        return _row(
          context,
          icon: Icons.auto_stories,
          eyebrow: 'Begin met lezen',
          title: 'Start je bijbelstudie',
          line: 'Lees dag voor dag door de Bijbel',
          onTap: () => onOpen(startHref),
        );
      case ResumeKind.other:
        // A kind a newer server sends that this build does not know.
        return _row(
          context,
          icon: Icons.menu_book_outlined,
          eyebrow: 'Waar je gebleven was',
          title: item.title,
          line: item.subtitle ?? '',
          onTap: () => onOpen(item.href),
        );
    }
  }

  /// Design 28b: thumbnail, eyebrow and title on one line, the lesson bar
  /// under it, "Verder" on the right. The whole card is the tap target; the
  /// pill is a label on it rather than a second button.
  Widget _compact(BuildContext context, ResumeItem item) {
    final scheme = Theme.of(context).colorScheme;
    final progress = item.progress;
    final isStudy = item.kind == ResumeKind.study;
    final href = item.kind == ResumeKind.start ? startHref : item.href;
    final chapter = item.kind == ResumeKind.chapter
        ? resumeTargetFor(item.href)
        : null;

    final title = switch (item.kind) {
      ResumeKind.start => 'Start je bijbelstudie',
      ResumeKind.chapter when chapter is ResumeChapter =>
        BibleBooks.toCanonical(chapter.book),
      _ => item.title,
    };
    // "Les 6 van 50 · Gerechtvaardigd door geloof" -> "Les 6 van 50".
    final line = switch (item.kind) {
      ResumeKind.study => item.subtitle?.split(' · ').first.trim() ?? '',
      ResumeKind.chapter when chapter is ResumeChapter =>
        'Hoofdstuk ${chapter.chapter}',
      ResumeKind.start => 'Lees dag voor dag door de Bijbel',
      _ => item.subtitle ?? '',
    };
    final eyebrow = item.kind == ResumeKind.start
        ? 'Begin met lezen'
        : 'Waar je gebleven was';

    if (flat) {
      // The Start card's row (design Verder_1): eyebrow, title, "Les N van M"
      // and a slim lesson bar on the left; the strip's dagdoel ring (handed
      // in through [FlatResumeTrailing]) and a chevron on the right. The text
      // block and the chevron both continue the study; the ring keeps its
      // own tap (the daily-goal sheet).
      final trailing = FlatResumeTrailing.maybeOf(context);
      final hasBar = isStudy && progress != null && progress.total > 0;
      return Semantics(
        button: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: InkWell(
                onTap: () => onOpen(href),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 6, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eyebrow,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.metaLabel.copyWith(color: AppTheme.teal),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyStrong.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (line.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          line,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.bodyMuted.copyWith(fontSize: 13),
                        ),
                      ],
                      if (hasBar) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: progress.fraction,
                            minHeight: 4,
                            backgroundColor: scheme.outline,
                            valueColor: AlwaysStoppedAnimation(AppTheme.teal),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            ?trailing,
            InkWell(
              onTap: () => onOpen(href),
              child: SizedBox(
                width: 32,
                child: Icon(Icons.chevron_right, size: 20, color: AppTheme.inkMuted),
              ),
            ),
          ],
        ),
      );
    }

    final row = Row(
      children: [
        if (isStudy)
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            child: SizedBox.square(dimension: 44, child: cover ?? const _PaintedCover()),
          )
        else
          IconChip(
            icon: item.kind == ResumeKind.start
                ? Icons.auto_stories
                : Icons.menu_book_outlined,
            size: 44,
            iconSize: 20,
          ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(eyebrow, style: AppTheme.metaLabel.copyWith(color: AppTheme.teal)),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.bodyStrong.copyWith(fontSize: 14, color: scheme.onSurface),
              ),
              if (progress != null && progress.total > 0) ...[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress.fraction,
                    minHeight: 4,
                    backgroundColor: scheme.outline,
                    valueColor: AlwaysStoppedAnimation(AppTheme.teal),
                  ),
                ),
                const SizedBox(height: 4),
              ],
              if (line.isNotEmpty)
                Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyMuted.copyWith(fontSize: 12),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _VerderPill(onTap: () => onOpen(href)),
      ],
    );

    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => onOpen(href),
      child: row,
    );
  }

  Widget _row(
    BuildContext context, {
    required IconData icon,
    required String eyebrow,
    required String title,
    required String line,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconChip(icon: icon, size: 56, iconSize: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(eyebrow, style: AppTheme.metaLabel.copyWith(color: AppTheme.teal)),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStrong.copyWith(fontSize: 14, color: scheme.onSurface),
                ),
                const SizedBox(height: 2),
                Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyMuted.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right, color: AppTheme.inkMuted),
        ],
      ),
    );
  }

  Widget _study(BuildContext context, ResumeItem item) {
    final scheme = Theme.of(context).colorScheme;
    final progress = item.progress;
    // "Les 6 van 50 · Gerechtvaardigd door geloof" -> "Les 6 van 50".
    final lessonLine = item.subtitle?.split(' · ').first.trim();

    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => onOpen(item.href),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                child: SizedBox.square(dimension: 56, child: cover ?? const _PaintedCover()),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Waar je gebleven was',
                      style: AppTheme.metaLabel.copyWith(color: AppTheme.teal),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyStrong.copyWith(fontSize: 14, color: scheme.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      lessonLine == null || lessonLine.isEmpty ? 'Verdergaan' : lessonLine,
                      style: AppTheme.bodyMuted.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (progress != null && progress.total > 0) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress.fraction,
                minHeight: 5,
                backgroundColor: scheme.outline,
                valueColor: AlwaysStoppedAnimation(AppTheme.teal),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'Verder met de les',
                style: AppTheme.caption.copyWith(color: AppTheme.teal, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 3),
              Icon(Icons.arrow_forward, size: 13, color: AppTheme.teal),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Verder" on the compact card: the same pill the plan card's "Lezen" is, so
/// the two main cards read as one family.
class _VerderPill extends StatelessWidget {
  const _VerderPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Material(
      color: AppTheme.tealFill,
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          child: Text(
            'Verder',
            style: AppTheme.pillLabel.copyWith(fontSize: 13, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

/// The banner ground without a picture, for a cover URL that fails to load.
class _PaintedCover extends StatelessWidget {
  const _PaintedCover();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.tealStrong, AppTheme.bannerEnd],
        ),
      ),
    );
  }
}
