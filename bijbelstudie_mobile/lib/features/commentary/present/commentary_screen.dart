import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../bible/present/bible_providers.dart';
import '../../settings/data/reading_settings.dart';
import 'commentary_pane.dart';
import '../../../i18n/i18n.dart';

/// Standalone commentary view.
///
/// The website only reaches this content through the study page's materials
/// pane, which is what [StudyMaterialsPane] mirrors. This screen keeps the
/// same two panes available on their own, for deep links and for the reader
/// who wants the commentary full width.
class CommentaryScreen extends ConsumerStatefulWidget {
  const CommentaryScreen({super.key});

  @override
  ConsumerState<CommentaryScreen> createState() => _CommentaryScreenState();
}

class _CommentaryScreenState extends ConsumerState<CommentaryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final location = ref.watch(readerLocationProvider);
    final settings = ref.watch(readingSettingsProvider);

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: SizedBox(
                height: 40,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    refLabel('${location.book} ${location.chapter}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.h1.copyWith(fontSize: 22),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AnimatedBuilder(
                animation: _tabController,
                builder: (context, _) => AppUnderlineTabs(
                  labels: [tr('commentary.commentary_screen.commentaar'), tr('commentary.commentary_screen.grondtekst')],
                  selectedIndex: _tabController.index,
                  onChanged: _tabController.animateTo,
                ),
              ),
            ),
            const RuleLine(),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  CommentaryPane(
                    location: location,
                    settings: settings,
                    // The screen a tap on a commentary note lands on: this
                    // pane is the one that takes the anchor and scrolls to it.
                    followNoteAnchor: true,
                  ),
                  OriginalTextPane(location: location),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
