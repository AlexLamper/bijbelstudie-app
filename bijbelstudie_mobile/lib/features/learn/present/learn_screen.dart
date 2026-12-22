import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../../../core/ui/server_image.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../data/learn_models.dart';
import '../data/learn_repository.dart';
import 'choose_study_view.dart';
import 'energy_screen.dart';
import 'learn_sheets.dart';
import 'learn_ui.dart';
import 'lesson_guide.dart';
import 'path_art/path_art_view.dart';
import 'path_view.dart';
import 'study_banner_surface.dart';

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

  Future<void> _choose(String studyId) async {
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
    } on LearnException catch (e) {
      _say(e.message);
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
      if (claimed && mounted) await _refresh();
      return;
    }
    // Something new needs energy; a finished lesson can always be reread.
    final reread =
        node.kind == 'lesson' &&
        (node.done || node.button.startsWith('Verder'));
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
    final async = ref.watch(learnStateProvider);
    final state = async.value;

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: state == null
            ? (async.hasError
                  ? AppEmptyState(
                      icon: Icons.wifi_off_outlined,
                      title: 'Je pad laadt niet',
                      description: '${async.error}',
                      action: SiteButton(
                        label: 'Opnieuw proberen',
                        expand: false,
                        onPressed: () => ref.invalidate(learnStateProvider),
                      ),
                    )
                  : const Center(child: AppLoader()))
            : _body(state),
      ),
    );
  }

  Widget _body(LearnState state) {
    final study = state.study;
    if (study == null || _choosing) {
      return ChooseStudyView(
        suggestions: state.suggestions,
        busy: _busy,
        onBegin: _choose,
        onBack: study == null ? null : () => setState(() => _choosing = false),
      );
    }
    if (state.finished && !_showPath) return _finished(state, study);

    // Once per step: bring the current node into view.
    if (_scrolledTo != state.currentId) {
      _scrolledTo = state.currentId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _currentKey.currentContext;
        if (target != null) Scrollable.ensureVisible(target, alignment: 0.3);
      });
    }

    return Column(
      children: [
        _head(state, study),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 5),
          child: _TopCard(
            eyebrow: state.topEyebrow,
            title: state.topTitle,
            image: study.image,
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
              PathBackdrop(mood: PathMood.of(study.title), scroll: _scroll),
              RefreshIndicator(
                color: AppTheme.teal,
                onRefresh: _refresh,
                child: SingleChildScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(top: 8, bottom: 40),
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

  Widget _head(LearnState state, LearnStudyCard study) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // Takes what the chips leave, so the study's name keeps its room.
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Semantics(
                    button: true,
                    label: 'Studie: ${study.title}. Wissel van studie',
                    excludeSemantics: true,
                    child: AppCard(
                      radius: 12,
                      padding: const EdgeInsets.fromLTRB(5, 5, 10, 5),
                      onTap: () => setState(() => _choosing = true),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 30,
                              height: 30,
                              child: ServerImage(
                                imagePath: study.image,
                                fallback: ColoredBox(color: AppTheme.tealSoft),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              study.shortName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.bodyStrong,
                            ),
                          ),
                          const SizedBox(width: 6),
                          LucideIcon(
                            LucideIcons.arrowLeftRight,
                            size: 14,
                            color: AppTheme.inkMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _GoalChip(
                xpToday: state.xpToday,
                xpGoal: state.xpGoal,
                onTap: () => showHowSheet(context),
              ),
              const SizedBox(width: 6),
              _Chip(
                label: 'Leesreeks: ${state.streak}',
                onTap: () => showReeksSheet(context, ref),
                icon: Icon(
                  Icons.local_fire_department,
                  size: 16,
                  color: state.streak > 0 ? AppTheme.flame : AppTheme.inkFaint,
                ),
                text: '${state.streak}',
              ),
              const SizedBox(width: 6),
              _Chip(
                label: state.energy.unlimited
                    ? 'Onbeperkte energie'
                    : 'Energie: ${state.energy.left} van ${state.energy.max}',
                onTap: state.energy.unlimited
                    ? null
                    : () => showEnergyScreen(context),
                icon: LucideIcon(
                  LucideIcons.zap,
                  size: 14,
                  color: AppTheme.teal,
                  strokeWidth: 2.4,
                ),
                text: state.energy.unlimited ? '∞' : '${state.energy.left}',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _finished(LearnState state, LearnStudyCard study) {
    final next = state.nextStudy;
    return LearnCentered(
      foot: [
        if (next != null)
          LearnButton(
            label: 'Begin met ${next.shortName}',
            trailing: Icons.arrow_forward_rounded,
            onPressed: _busy ? null : () => _choose(next.id),
          ),
        LearnButton(
          label: 'Andere studie kiezen',
          kind: LearnBtnKind.secondary,
          onPressed: () => setState(() => _choosing = true),
        ),
        LearnButton(
          label: 'Bekijk je pad',
          kind: LearnBtnKind.text,
          onPressed: () => setState(() => _showPath = true),
        ),
      ],
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 170,
            child: ServerImage(
              imagePath: study.image,
              fallback: ColoredBox(color: AppTheme.tealSoft),
            ),
          ),
        ),
        LearnEyebrow('Na les ${study.lessonCount}'),
        Text(
          '${study.title} afgerond',
          style: AppTheme.screenTitle.copyWith(fontSize: 26, height: 1.2),
        ),
        LearnTiles([
          LearnTile(
            value: '${study.lessonCount}',
            label: study.lessonCount == 1 ? 'les' : 'lessen',
            accent: true,
          ),
          LearnTile(value: '${state.xp}', label: 'XP'),
          if (state.percentCorrect != null)
            LearnTile(value: '${state.percentCorrect}%', label: 'goed'),
        ]),
        if (next != null)
          LearnCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LearnEyebrow('Volgende op je pad'),
                const SizedBox(height: 4),
                Text(
                  next.title,
                  style: AppTheme.bodyStrong.copyWith(fontSize: 16),
                ),
                Text(
                  'Je kunt ook zelf iets anders kiezen',
                  style: AppTheme.caption.copyWith(color: AppTheme.inkMuted),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The daily XP goal as a chip: a ring that fills, a green tick once reached.
class _GoalChip extends StatelessWidget {
  const _GoalChip({
    required this.xpToday,
    required this.xpGoal,
    required this.onTap,
  });

  final int xpToday;
  final int xpGoal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = xpGoal > 0 && xpToday >= xpGoal;
    final fraction = xpGoal <= 0 ? 0.0 : (xpToday / xpGoal).clamp(0.0, 1.0);
    return _Chip(
      label: done
          ? 'Dagelijks doel gehaald: $xpToday XP'
          : 'Dagelijks doel: $xpToday van $xpGoal XP',
      onTap: onTap,
      icon: done
          ? Icon(Icons.check_circle_rounded, size: 17, color: AppTheme.success)
          : TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: fraction),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOut,
              builder: (context, value, _) => SizedBox.square(
                dimension: 14,
                child: CircularProgressIndicator(
                  value: value,
                  strokeWidth: 3.2,
                  strokeCap: StrokeCap.round,
                  backgroundColor: AppTheme.ruleStrong,
                  color: AppTheme.teal,
                ),
              ),
            ),
      text: '$xpToday/$xpGoal',
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final String label;
  final Widget icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: AppTheme.surface,
        shape: StadiumBorder(side: BorderSide(color: AppTheme.rule)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
            height: 32,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon,
                  const SizedBox(width: 5),
                  Text(
                    text,
                    style: AppTheme.bodyStrong.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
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

/// The low banner above the path: which lesson, over the study's own photo,
/// with a book on the right that opens the guide to it.
class _TopCard extends StatelessWidget {
  const _TopCard({
    required this.eyebrow,
    required this.title,
    required this.image,
    required this.onGuide,
  });

  final String eyebrow;
  final String title;
  final String image;
  final VoidCallback onGuide;

  @override
  Widget build(BuildContext context) {
    return StudyBannerSurface(
      image: image,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: AppHaptics.tap(onGuide),
          child: Semantics(
            button: true,
            label: '$eyebrow, $title. Over deze les',
            excludeSemantics: true,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          LearnEyebrow(eyebrow, color: const Color(0xE6FFFFFF)),
                          const SizedBox(height: 1),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bodyStrong.copyWith(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(width: 2, color: const Color(0x80083F3A)),
                  const SizedBox(
                    width: 58,
                    child: Center(
                      child: LucideIcon(
                        LucideIcons.bookOpen,
                        size: 23,
                        color: Colors.white,
                        strokeWidth: 2.2,
                      ),
                    ),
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
