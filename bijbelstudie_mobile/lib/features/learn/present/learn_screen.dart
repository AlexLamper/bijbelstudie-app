import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/server_image.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../data/learn_models.dart';
import '../data/learn_repository.dart';
import 'choose_study_view.dart';
import 'energy_screen.dart';
import 'learn_sheets.dart';
import 'learn_ui.dart';
import 'path_view.dart';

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

    final index = state.lessonsDone;
    return Column(
      children: [
        _head(state, study),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 5),
          child: _TopCard(
            eyebrow: state.topEyebrow,
            title: state.topTitle,
            image: study.image,
            done: index,
            total: study.lessonCount,
            onExplain: () => _open(
              state.topDay == null
                  ? '/studies/${study.id}'
                  : '/studie/${study.id}/${state.topDay}',
            ),
          ),
        ),
        if (state.reviewCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              onTap: () => state.energy.empty
                  ? showEnergyScreen(context)
                  : _open('/studie/ronde?kind=review'),
              child: Row(
                children: [
                  LucideIcon(
                    LucideIcons.refreshCw,
                    size: 22,
                    color: AppTheme.tealStrong,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${state.reviewCount} ${state.reviewCount == 1 ? 'vraag' : 'vragen'} om te herhalen',
                          style: AppTheme.bodyStrong,
                        ),
                        Text(
                          'Van eerder${state.energy.unlimited ? '' : ' - ${state.reviewCost} energie'}',
                          style: AppTheme.caption.copyWith(
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 18, color: AppTheme.inkMuted),
                ],
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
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
          const SizedBox(height: 10),
          _GoalBar(
            xpToday: state.xpToday,
            xpGoal: state.xpGoal,
            onTap: () => showHowSheet(context),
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

/// Daily XP goal as a labelled horizontal bar; turns green once reached.
class _GoalBar extends StatelessWidget {
  const _GoalBar({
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
    final color = done ? AppTheme.success : AppTheme.teal;
    return Semantics(
      button: true,
      label: 'Dagelijks doel: $xpToday van $xpGoal XP',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Dagelijks doel', style: AppTheme.bodyStrong),
                ),
                Text(
                  done ? 'Gehaald! $xpToday XP' : '$xpToday van $xpGoal XP',
                  style: AppTheme.caption.copyWith(
                    color: done ? AppTheme.success : AppTheme.inkMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: fraction),
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOut,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  backgroundColor: AppTheme.rule,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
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

/// The banner above the path: which lesson, over the study's own photo.
class _TopCard extends StatelessWidget {
  const _TopCard({
    required this.eyebrow,
    required this.title,
    required this.image,
    required this.done,
    required this.total,
    required this.onExplain,
  });

  final String eyebrow;
  final String title;
  final String image;
  final int done;
  final int total;
  final VoidCallback onExplain;

  static const _fill = Color(0xFF0F766E);

  Widget _bar() {
    const current = Color(0xFF99F6E4);
    const rest = Color(0x4DFFFFFF);
    // Long studies (a bible book): one bar, fifty segments say nothing.
    if (total > 14) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(
          value: total == 0 ? 0 : done / total,
          minHeight: 6,
          color: Colors.white,
          backgroundColor: rest,
        ),
      );
    }
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: i < done ? Colors.white : (i == done ? current : rest),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _fill,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Color(0xFF0A4F49), offset: Offset(0, 5)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.6,
                heightFactor: 1,
                child: ServerImage(
                  imagePath: image,
                  fallback: const ColoredBox(color: _fill),
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  stops: [0.42, 0.75, 1],
                  colors: [_fill, Color(0x8C0F766E), Color(0x330F766E)],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LearnEyebrow(eyebrow, color: const Color(0xE6FFFFFF)),
                const SizedBox(height: 3),
                Text(
                  title,
                  style: AppTheme.bodyStrong.copyWith(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _bar()),
                    const SizedBox(width: 10),
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: onExplain,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              LucideIcon(
                                LucideIcons.bookOpen,
                                size: 15,
                                color: _fill,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Uitleg',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _fill,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
