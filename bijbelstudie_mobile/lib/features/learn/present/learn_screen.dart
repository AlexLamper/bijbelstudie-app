import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../daily_goal/present/daily_goal_moments.dart';
import '../../daily_goal/present/daily_goal_providers.dart';
import '../../daily_goal/present/daily_goal_sheet.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../leerpad/data/lesson_place_store.dart';
import '../../onboarding/present/tour_controller.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../data/learn_models.dart';
import '../data/learn_repository.dart';
import 'choose_study_view.dart';
import 'energy_screen.dart';
import 'learn_sheets.dart';
import 'learn_stat_bar.dart';
import 'learn_ui.dart';
import 'lesson_guide.dart';
import 'path_art/path_art_view.dart';
import 'path_view.dart';
import 'study_banner_surface.dart';
import '../../../i18n/i18n.dart';

/// What the button of a lesson already begun starts with.
String get _continueWord => tr('learn.learn_screen.verder');

/// The Studies tab: "Mijn pad" for the chosen study, or the choice of one.
class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key});

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  final _currentKey = GlobalKey();
  final _scroll = ScrollController();
  bool _choosing = false;
  bool _showPath = false;
  bool _busy = false;
  String? _scrolledTo;

  /// The last place the guide asked for, once it has been followed.
  GuideLearnRequest? _guided;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(learnStateProvider);
    ref.invalidate(dashboardProvider);
    await ref.read(learnStateProvider.future);
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Puts another book on the path. False when that did not work out.
  Future<bool> _choose(String studyId, {bool quiet = false}) async {
    setState(() => _busy = true);
    try {
      await ref.read(learnRepositoryProvider).choose(studyId);
      await _refresh();
      if (mounted) {
        setState(() {
          _choosing = false;
          _showPath = false;
          _scrolledTo = null;
        });
      }
      return true;
    } on LearnException catch (e) {
      if (!quiet) _say(e.message);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Opens a screen from the path and re-reads the path when it comes back.
  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) ref.invalidate(learnStateProvider);
  }

  Future<void> _start(LearnState state, LearnNode node) async {
    final study = state.study!;
    if (node.kind == 'chest') {
      final claimed = await showChestScreen(
        context,
        node: node,
        studyId: study.id,
      );
      if (claimed && mounted) {
        unawaited(ref.read(treeStateProvider.notifier).refresh());
        await _refresh();
      }
      return;
    }
    // Something new needs energy; a finished lesson can always be reread.
    final reread =
        node.kind == 'lesson' &&
        (node.done ||
            node.button.startsWith('Verder') ||
            node.button.startsWith(_continueWord));
    if (state.energy.empty && !reread) {
      await showEnergyScreen(context);
      return;
    }
    await _open(switch (node.kind) {
      'lesson' => '/studie/${study.id}/${node.day}',
      'practice' =>
        '/studie/ronde?kind=practice&studie=${study.id}&ref=${node.day}',
      _ => '/studie/ronde?kind=test&studie=${study.id}&ref=${node.part}',
    });
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final asked = ref.watch(guideLearnRequestProvider);
    if (asked != null && !identical(asked, _guided)) {
      _guided = asked;
      _choosing = asked.choosing;
      // The banner the guide points at is not on the page of a finished book.
      _showPath = true;
    }
    final async = ref.watch(learnStateProvider);
    final studyId = async.value?.study?.id;
    final state = async.value?.withBegun({
      for (final (id, day) in ref.watch(lessonPlacesProvider))
        if (id == studyId) day,
    });

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: state == null
          ? (async.hasError
                ? _PathError(onRetry: () => ref.invalidate(learnStateProvider))
                : const Center(child: AppLoader()))
          : _body(state),
    );
  }

  Widget _body(LearnState state) {
    final study = state.study;
    if (study == null || _choosing) {
      return TourAnchor(
        id: TourAnchorIds.learnChoice,
        child: ChooseStudyView(
          suggestions: state.suggestions,
          following: study,
          followingDone: state.lessonsDone,
          // The sheet of the book says it when this fails.
          onBegin: (id) => _choose(id, quiet: true),
          onBack: study == null
              ? null
              : () => setState(() => _choosing = false),
        ),
      );
    }
    if (state.finished && !_showPath) return _finished(state, study);

    // Once per step: bring the current node into view, just under the banner.
    if (_scrolledTo != state.currentId) {
      _scrolledTo = state.currentId;
      WidgetsBinding.instance.addPostFrameCallback((_) => _toCurrent());
    }

    return Column(
      children: [
        DailyGoalMoments(
          builder: (context, burst) => LearnStatBar(
            state: state,
            goal: ref.watch(dailyGoalProvider.select((s) => s.progress)),
            burst: burst,
            onGoal: () => showDailyGoalSheet(context),
            onStreak: () => showReeksSheet(context, ref),
            onEnergy: () => showEnergyScreen(context),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 9),
          child: _TopCard(
            study: study.title,
            eyebrow: state.topEyebrow,
            title: state.topTitle,
            image: study.image,
            onChoose: () => setState(() => _choosing = true),
            onGuide: () => showLessonGuide(
              context,
              state: state,
              onStart: () {
                final node = state.nodes
                    .where((n) => n.id == state.currentId)
                    .firstOrNull;
                if (node != null) _start(state, node);
              },
            ),
          ),
        ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              PathBackdrop(mood: PathMood.of('${study.title} ${bookKey(study.shortName)}'), scroll: _scroll),
              RefreshIndicator(
                color: AppTheme.teal,
                onRefresh: _refresh,
                child: SingleChildScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: PathView(
                    nodes: state.nodes,
                    currentId: state.currentId,
                    busy: _busy,
                    currentKey: _currentKey,
                    onStart: (node) => _start(state, node),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Leaves the START tag, and a section title right above it, in sight.
  void _toCurrent() {
    final target = _currentKey.currentContext?.findRenderObject();
    if (target == null || !_scroll.hasClients) return;
    final at = RenderAbstractViewport.of(target).getOffsetToReveal(target, 0);
    _scroll.jumpTo(
      (at.offset - PathView.above(_currentNodeHasTitle)).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      ),
    );
  }

  bool get _currentNodeHasTitle {
    final state = ref.read(learnStateProvider).value;
    return state != null && PathView.titled(state.nodes, state.currentId);
  }

  Widget _finished(LearnState state, LearnStudyCard study) {
    final next = state.nextStudy;
    final count = study.lessonCount;
    // The white runs up under the status bar.
    return ColoredBox(
      color: AppTheme.surface,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: LearnIconButton(
                  icon: LucideIcons.x,
                  label: tr('learn.learn_screen.sluiten-terug-naar-je-pad'),
                  onTap: () => setState(() => _showPath = true),
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 24).clamp(
                        0,
                        double.infinity,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ArtPicture(
                          'trail',
                          size: constraints.maxHeight < 420 ? 150 : 216,
                        ),
                        const SizedBox(height: 22),
                        Text(
                          tr('learn.learn_screen.afgerond', {'title': study.title}),
                          textAlign: TextAlign.center,
                          style: AppTheme.h1.copyWith(
                            fontSize: 28,
                            letterSpacing: -.5,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 270),
                          child: Text(
                            count == 1
                                ? tr('learn.learn_screen.je-hebt-de-les-gedaan-mooi')
                                : tr('learn.learn_screen.je-hebt-alle-lessen-gedaan-mooi', {'count': count}),
                            textAlign: TextAlign.center,
                            style: AppTheme.body.copyWith(
                              fontSize: 16,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                        ),
                        if (state.percentCorrect != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            tr('learn.learn_screen.van-de-vragen-goed', {'percentCorrect': state.percentCorrect}),
                            textAlign: TextAlign.center,
                            style: AppTheme.meta,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            LearnFoot([
              if (next != null)
                LearnButton(
                  label: tr('learn.learn_screen.verder-met', {'shortName': next.shortName}),
                  onPressed: _busy ? null : () => _choose(next.id),
                ),
              LearnButton(
                label: tr('learn.learn_screen.kies-een-ander-boek'),
                kind: next == null ? LearnBtnKind.primary : LearnBtnKind.text,
                size: next == null ? AppButtonSize.large : AppButtonSize.medium,
                onPressed: () => setState(() => _choosing = true),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// The path did not come in: no connection, nearly always.
class _PathError extends StatelessWidget {
  const _PathError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
        child: Column(
          children: [
            const ArtPicture('lamp', size: 124, awake: false),
            const SizedBox(height: 14),
            Text(tr('learn.learn_screen.je-pad-laadt-niet'), style: AppTheme.h2),
            const SizedBox(height: 6),
            Text(
              tr('learn.learn_screen.geen-verbinding-controleer-je-internet-en'),
              textAlign: TextAlign.center,
              style: AppTheme.body,
            ),
            const SizedBox(height: 20),
            LearnButton(
              label: tr('learn.learn_screen.opnieuw-proberen'),
              size: AppButtonSize.medium,
              expand: false,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

/// The low banner above the path: which lesson, over the study's own photo.
/// The banner itself changes the book; the book on the right tells about the
/// lesson.
class _TopCard extends StatelessWidget {
  const _TopCard({
    required this.study,
    required this.eyebrow,
    required this.title,
    required this.image,
    required this.onChoose,
    required this.onGuide,
  });

  final String study;
  final String eyebrow;
  final String title;
  final String image;
  final VoidCallback onChoose;
  final VoidCallback onGuide;

  @override
  Widget build(BuildContext context) {
    return StudyBannerSurface(
      image: image,
      child: Material(
        type: MaterialType.transparency,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 75),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: TourAnchor(
                    id: TourAnchorIds.learnBanner,
                    child: Semantics(
                      button: true,
                      label: tr('learn.learn_screen.ander-bijbelboek-kiezen', {'study': study, 'title': title}),
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: AppHaptics.tap(onChoose),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      eyebrow.toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.eyebrow.copyWith(
                                        fontSize: 10.5,
                                        height: 1.4,
                                        color: const Color(0xEBFFFFFF),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.h2.copyWith(
                                        fontSize: 17,
                                        letterSpacing: -.2,
                                        height: 1.3,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                width: 30,
                                height: 30,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: Color(0x33FFFFFF),
                                  shape: BoxShape.circle,
                                ),
                                child: const LucideIcon(
                                  LucideIcons.chevronDown,
                                  size: 17,
                                  color: Colors.white,
                                  strokeWidth: 2.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(width: 2, color: const Color(0x80083F3A)),
                Semantics(
                  button: true,
                  label: tr('learn.learn_screen.over-deze-les'),
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: AppHaptics.tap(onGuide),
                    child: const SizedBox(
                      width: 56,
                      child: Center(
                        child: LucideIcon(
                          LucideIcons.bookOpen,
                          size: 22,
                          color: Colors.white,
                          strokeWidth: 2.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
