import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/server_image.dart';
import '../../studies/present/chapter_picker_sheet.dart';
import '../../leerpad/data/leerpad_data.dart';
import '../data/learn_models.dart';
import '../data/learn_repository.dart';
import 'learn_ui.dart';

/// "Waarmee wil je beginnen?": three suggestions, the rest below on request.
class ChooseStudyView extends ConsumerStatefulWidget {
  const ChooseStudyView({
    super.key,
    required this.suggestions,
    required this.onBegin,
    required this.busy,
    this.onBack,
  });

  final List<LearnStudyCard> suggestions;
  final ValueChanged<String> onBegin;
  final bool busy;

  /// Back to the path, when one is already being followed.
  final VoidCallback? onBack;

  @override
  ConsumerState<ChooseStudyView> createState() => _ChooseStudyViewState();
}

class _ChooseStudyViewState extends ConsumerState<ChooseStudyView> {
  static const _page = 9;

  LearnStudyCard? _picked;
  bool _expanded = false;
  String _query = '';
  int _shown = _page;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final studies = ref.watch(learnStudiesProvider);
    // The bible books with interactive lessons lead the list. Their cards come
    // with the full list, so they join once that has answered.
    final interactive = [
      for (final id in leerpadStudyIds)
        ?studies.value?.where((s) => s.id == id).firstOrNull,
    ];
    final interactiveIds = interactive.map((s) => s.id).toSet();
    final suggestions = [
      ...interactive,
      ...widget.suggestions.where((s) => !interactiveIds.contains(s.id)),
    ];
    final picked = _picked ?? suggestions.firstOrNull;
    final all = _expanded ? studies : null;
    final suggested = suggestions.map((s) => s.id).toSet();
    final query = _query.trim().toLowerCase();
    final rest = (all?.value ?? const <LearnStudyCard>[])
        // While searching, a suggested study is found as well.
        .where(
          (s) => query.isEmpty
              ? !suggested.contains(s.id)
              : s.search.contains(query),
        )
        .toList();

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              if (widget.onBack != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back, size: 16),
                    label: const Text('Mijn pad'),
                  ),
                ),
              Text(
                widget.onBack == null
                    ? 'Waarmee wil je beginnen?'
                    : 'Kies een studie',
                style: AppTheme.screenTitle.copyWith(fontSize: 24, height: 1.2),
              ),
              const SizedBox(height: 4),
              Text(
                'Kies 1 studie. Wisselen kan altijd.',
                style: AppTheme.bodyMuted,
              ),
              const SizedBox(height: 16),
              for (final study in suggestions)
                _Option(
                  study: study,
                  on: picked?.id == study.id,
                  tag: interactiveIds.contains(study.id)
                      ? 'Nieuw: interactieve lessen'
                      : study.id == widget.suggestions.firstOrNull?.id
                      ? 'Past bij jou'
                      : null,
                  onTap: () => setState(() => _picked = study),
                ),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() {
                  _expanded = !_expanded;
                  _shown = _page;
                  _query = '';
                }),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _expanded
                            ? 'Verberg alle studies'
                            : 'Laat alle studies zien',
                        style: AppTheme.bodyStrong.copyWith(
                          color: AppTheme.inkMuted,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        _expanded ? Icons.expand_less : Icons.expand_more,
                        size: 18,
                        color: AppTheme.inkMuted,
                      ),
                    ],
                  ),
                ),
              ),
              if (_expanded) ...[
                TextField(
                  onChanged: (value) => setState(() {
                    _query = value;
                    _shown = _page;
                  }),
                  decoration: const InputDecoration(
                    hintText: 'Bijbelboek, persoon of thema',
                    prefixIcon: Icon(Icons.search, size: 18),
                  ),
                ),
                const SizedBox(height: 10),
                SiteOutlineButton(
                  label: 'Kies een hoofdstuk',
                  icon: Icons.menu_book_outlined,
                  onPressed: () => showChapterPickerSheet(context),
                ),
                const SizedBox(height: 14),
                if (all!.isLoading && !all.hasValue)
                  const Padding(padding: EdgeInsets.all(24), child: AppLoader())
                else if (all.hasError && !all.hasValue)
                  Text(
                    'De studies laden niet. Controleer je verbinding.',
                    textAlign: TextAlign.center,
                    style: AppTheme.bodyMuted,
                  )
                else if (rest.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'Niets gevonden. Probeer de naam van een bijbelboek, een persoon of een thema.',
                      textAlign: TextAlign.center,
                      style: AppTheme.bodyMuted,
                    ),
                  ),
                for (final study in rest.take(_shown))
                  _Option(
                    study: study,
                    on: picked?.id == study.id,
                    onTap: () => setState(() => _picked = study),
                  ),
                if (rest.length > _shown) ...[
                  SiteOutlineButton(
                    label: 'Meer tonen',
                    height: 42,
                    onPressed: () => setState(() => _shown += _page),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$_shown van ${rest.length}',
                    textAlign: TextAlign.center,
                    style: AppTheme.caption.copyWith(color: AppTheme.inkFaint),
                  ),
                ],
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: LearnButton(
            label: picked == null ? 'Begin' : 'Begin met ${picked.shortName}',
            trailing: Icons.arrow_forward_rounded,
            onPressed: widget.busy || picked == null
                ? null
                : () => widget.onBegin(picked.id),
          ),
        ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.study,
    required this.on,
    this.tag,
    required this.onTap,
  });

  final LearnStudyCard study;
  final bool on;
  final String? tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        selected: on,
        child: Pressable(
          scale: 0.98,
          child: GestureDetector(
            onTap: AppHaptics.tap(onTap),
            child: Container(
              padding: EdgeInsets.all(on ? 9 : 10),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: on ? AppTheme.teal : AppTheme.rule,
                  width: on ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 96,
                      height: 74,
                      child: ServerImage(
                        imagePath: study.image,
                        fallback: ColoredBox(color: AppTheme.tealSoft),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (tag != null) ...[
                          Text(
                            tag!,
                            style: AppTheme.caption.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.tealStrong,
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        Text(
                          study.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.bodyStrong.copyWith(fontSize: 15),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${study.lessonCount} ${study.lessonCount == 1 ? 'les' : 'lessen'} · ±${study.avgMinutes} min per les',
                          style: AppTheme.caption.copyWith(
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on ? AppTheme.teal : AppTheme.surface,
                      border: on
                          ? null
                          : Border.all(color: AppTheme.ruleStrong, width: 2),
                    ),
                    child: on
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : null,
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
