import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../learn/present/learn_ui.dart';
import '../data/leerpad_data.dart';
import '../domain/leerpad_models.dart';
import 'lesson_runner.dart';

const _dailyGoalXp = 15;
const _wave = <double>[0, -44, -62, -34, 14, 52, 38];

/// The learning path of one course: lessons, practice, chest and test.
class LeerpadScreen extends ConsumerWidget {
  const LeerpadScreen({super.key, this.courseId = 'markus'});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final course = ref.watch(leerpadCourseProvider(courseId));
    final progress = ref.watch(leerpadProgressProvider(courseId));
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        backgroundColor: AppTheme.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Leerpad', style: AppTheme.screenTitle),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'reset') {
                ref.read(leerpadProgressProvider(courseId).notifier).reset();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'reset', child: Text('Voortgang wissen')),
            ],
          ),
        ],
      ),
      body: course.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Het leerpad kon niet worden geladen.\n$e')),
        data: (c) => _Path(
          course: c,
          progress: progress.value ?? const LeerpadProgress(),
        ),
      ),
    );
  }
}

class _Path extends ConsumerWidget {
  const _Path({required this.course, required this.progress});

  final LeerpadCourse course;
  final LeerpadProgress progress;

  int get _current {
    for (var i = 0; i < course.nodes.length; i++) {
      if (!progress.done.contains(course.nodes[i].id)) return i;
    }
    return course.nodes.length;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = _current;
    final xpToday = progress.xpDay;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 48),
      children: [
        Row(
          children: [
            _Chip(icon: Icons.local_fire_department, text: '${progress.streak}', color: AppTheme.flame),
            const SizedBox(width: 8),
            _Chip(icon: Icons.bolt, text: '${progress.xp} XP', color: AppTheme.teal),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Dagdoel $xpToday/$_dailyGoalXp XP', style: AppTheme.caption),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: (xpToday / _dailyGoalXp).clamp(0, 1).toDouble(),
                      minHeight: 8,
                      color: AppTheme.teal,
                      backgroundColor: AppTheme.rule,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.teal,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(course.partTitle.toUpperCase(),
                  style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
              const SizedBox(height: 4),
              const Text('Markus: Wie is Jezus?',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < course.nodes.length; i++)
          _NodeRow(
            node: course.nodes[i],
            index: i,
            done: progress.done.contains(course.nodes[i].id),
            active: i == current,
            locked: i > current,
            onTap: () => _open(context, ref, course.nodes[i], i == current),
          ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.paperSunken,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(Icons.lock_outline, color: AppTheme.inkFaint),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Deel 2 komt binnenkort: Markus 4 t/m 8.',
                    style: AppTheme.bodyStrong.copyWith(color: AppTheme.inkMuted)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _open(BuildContext context, WidgetRef ref, LeerpadNode node, bool isCurrent) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(node.title, style: AppTheme.screenTitle),
              const SizedBox(height: 6),
              Text(node.sub, style: AppTheme.bodyLead),
              const SizedBox(height: 4),
              Text('+${node.xp} XP', style: AppTheme.caption),
              const SizedBox(height: 16),
              if (progress.done.contains(node.id) || isCurrent)
                LearnButton(
                  label: progress.done.contains(node.id)
                      ? 'Opnieuw doen'
                      : (node.kind == LeerpadNodeKind.chest ? 'Kist openen' : 'Starten'),
                  onPressed: () {
                    Navigator.pop(sheet);
                    _start(context, ref, node);
                  },
                )
              else
                const LearnButton(label: 'Rond eerst het vorige af', onPressed: null, kind: LearnBtnKind.off),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _start(BuildContext context, WidgetRef ref, LeerpadNode node) async {
    final notifier = ref.read(leerpadProgressProvider(course.id).notifier);
    final already = progress.done.contains(node.id);
    if (node.kind == LeerpadNodeKind.chest) {
      await notifier.complete(node.id, already ? 0 : node.xp);
      if (context.mounted && !already) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kist geopend: +${node.xp} XP')),
        );
      }
      return;
    }
    final byId = course.questions;
    final LeerpadLesson? lesson = node.lessonId == null ? null : course.lessons[node.lessonId];
    final steps = lesson != null
        ? lesson.steps
        : [for (final id in node.questions) if (byId[id] != null) byId[id]!];
    final mode = switch (node.kind) {
      LeerpadNodeKind.lesson => RunMode.lesson,
      LeerpadNodeKind.practice => RunMode.practice,
      _ => RunMode.test,
    };
    final result = await Navigator.of(context).push<RunResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => LessonRunner(
          book: course.book,
          chapter: lesson?.chapter ?? 1,
          title: node.title,
          steps: steps,
          mode: mode,
        ),
      ),
    );
    if (result == null || !context.mounted) return;
    final passed = node.kind != LeerpadNodeKind.test || result.correct >= node.pass;
    if (passed) await notifier.complete(node.id, already ? 0 : node.xp);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(passed ? 'Goed gedaan!' : 'Net niet gehaald'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (result.total > 0) Text('${result.correct} van ${result.total} vragen in één keer goed.'),
            if (passed && !already) Text('+${node.xp} XP'),
            if (!passed) Text('Je hebt ${node.pass} goede antwoorden nodig. Probeer het nog eens.'),
            if (passed && lesson != null && lesson.learned.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Dit heb je geleerd:', style: TextStyle(fontWeight: FontWeight.w700)),
              for (final l in lesson.learned)
                Padding(padding: const EdgeInsets.only(top: 4), child: Text('- $l')),
            ],
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Verder'))],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text, required this.color});
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppTheme.rule),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(text, style: AppTheme.bodyStrong.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}

class _NodeRow extends StatelessWidget {
  const _NodeRow({
    required this.node,
    required this.index,
    required this.done,
    required this.active,
    required this.locked,
    required this.onTap,
  });

  final LeerpadNode node;
  final int index;
  final bool done;
  final bool active;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final icon = switch (node.kind) {
      LeerpadNodeKind.lesson => Icons.menu_book,
      LeerpadNodeKind.practice => Icons.fitness_center,
      LeerpadNodeKind.chest => Icons.redeem,
      LeerpadNodeKind.test => Icons.emoji_events,
    };
    final base = done ? AppTheme.positive : (locked ? AppTheme.ruleStrong : AppTheme.teal);
    final face = locked ? AppTheme.rule : base;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Transform.translate(
        offset: Offset(_wave[index % _wave.length], 0),
        child: Column(
          children: [
            if (active)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.teal, width: 2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('START', style: TextStyle(color: AppTheme.teal, fontWeight: FontWeight.w800)),
              ),
            GestureDetector(
              onTap: onTap,
              child: Container(
                width: 76,
                height: 70,
                decoration: BoxDecoration(
                  color: face,
                  borderRadius: BorderRadius.circular(40),
                  boxShadow: [BoxShadow(color: base.withValues(alpha: 0.55), offset: const Offset(0, 6))],
                ),
                child: Icon(
                  done ? Icons.check : (locked ? Icons.lock : icon),
                  color: locked ? AppTheme.inkFaint : Colors.white,
                  size: 32,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(node.title, style: AppTheme.caption.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
