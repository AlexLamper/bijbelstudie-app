import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../domain/ranking.dart';
import 'ranking_podium.dart';
import 'ranking_providers.dart';
import 'ranking_sheet.dart';

const double _rowHeight = 60;

class RankingScreen extends ConsumerStatefulWidget {
  const RankingScreen({super.key});

  @override
  ConsumerState<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends ConsumerState<RankingScreen> {
  RankingPeriod _period = RankingPeriod.month;

  @override
  void initState() {
    super.initState();
    // The card on Start keeps the month alive; opening the list reads it anew.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(rankingProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final ranking = ref.watch(rankingProvider(_period));
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(context),
            _Tabs(
              selected: _period.index,
              onChanged: (i) => setState(() => _period = RankingPeriod.values[i]),
            ),
            Expanded(
              child: Material(
                color: AppTheme.paper,
                child: ranking.when(
                  skipError: true,
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, _) => _Message(
                    'De ranglijst kon niet worden geladen.',
                    onRetry: () => ref.invalidate(rankingProvider(_period)),
                  ),
                  data: (data) => data == null
                      ? const _Message('De ranglijst is nog niet beschikbaar.')
                      : _Board(
                          key: ValueKey(_period),
                          ranking: data,
                          period: _period,
                          onRefresh: () =>
                              ref.refresh(rankingProvider(_period).future),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => SizedBox(
        height: 62,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 12, 8),
          child: Row(
            children: [
              _IconButton(
                label: 'Terug',
                icon: LucideIcons.chevronLeft,
                size: 25,
                onTap: () =>
                    context.canPop() ? context.pop() : context.go('/dashboard'),
              ),
              const SizedBox(width: 2),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Ranglijst',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.h1.copyWith(fontSize: 22, height: 1.2),
                  ),
                ),
              ),
              _IconButton(
                label: 'Instellingen van de ranglijst',
                icon: LucideIcons.settings,
                size: 21,
                onTap: () => showRankingSheet(context),
              ),
            ],
          ),
        ),
      );
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.label,
    required this.icon,
    required this.size,
    required this.onTap,
  });

  final String label;
  final String icon;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: label,
        onPressed: onTap,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 40, height: 40),
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        icon: LucideIcon(icon, size: size, color: AppTheme.inkMuted),
      );
}

/// "Deze maand" and "Altijd", each half the width, with a sliding line.
class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.onChanged});

  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Container(
      height: 49,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.rule)),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Row(
            children: [
              for (final (i, name) in const ['Deze maand', 'Altijd'].indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == selected,
                    child: InkWell(
                      onTap: () => onChanged(i),
                      child: SizedBox(
                        height: 48,
                        child: Center(
                          child: Text(
                            name,
                            style: TextStyle(
                              fontFamily: AppTheme.sansFontName,
                              fontSize: 14.5,
                              fontWeight: i == selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: i == selected
                                  ? AppTheme.tealStrong
                                  : AppTheme.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            height: 3,
            child: IgnorePointer(
              child: AnimatedAlign(
                duration: still ? Duration.zero : const Duration(milliseconds: 260),
                curve: const Cubic(.33, 1, .68, 1),
                alignment: Alignment(selected == 0 ? -1 : 1, 0),
                child: FractionallySizedBox(
                  widthFactor: .5,
                  heightFactor: 1,
                  child: ColoredBox(color: AppTheme.teal),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, textAlign: TextAlign.center, style: AppTheme.body),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                AppButton(
                  label: 'Probeer opnieuw',
                  onPressed: onRetry,
                  kind: AppButtonKind.secondary,
                  expand: false,
                ),
              ],
            ],
          ),
        ),
      );
}

/// Podium and list. The reader's own row stays at the bottom edge while its
/// place in the list is still below the screen.
class _Board extends StatefulWidget {
  const _Board({
    super.key,
    required this.ranking,
    required this.period,
    required this.onRefresh,
  });

  final Ranking ranking;
  final RankingPeriod period;
  final Future<void> Function() onRefresh;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  final _view = GlobalKey();
  final _mine = GlobalKey();
  bool _pinned = false;

  void _place() {
    if (!mounted) return;
    final view = _view.currentContext?.findRenderObject() as RenderBox?;
    final row = _mine.currentContext?.findRenderObject() as RenderBox?;
    var pinned = false;
    if (view != null && row != null && row.hasSize) {
      final top = row.localToGlobal(Offset.zero, ancestor: view).dy;
      pinned = top + _rowHeight > view.size.height + .5;
    }
    if (pinned != _pinned) setState(() => _pinned = pinned);
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _place());
    final rows = widget.ranking.rows;
    final list = [...rows.skip(3)];
    final me = widget.ranking.me;
    // Below the top the server sends: still shown, at the end of the list.
    if (me != null && !rows.any((r) => r.isMe)) list.add(me);
    final mine = list.where((r) => r.isMe).firstOrNull;

    return Stack(
      key: _view,
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (_) {
            _place();
            return false;
          },
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        widget.period == RankingPeriod.month
                            ? 'Deze maand heeft nog niemand XP verdiend.'
                            : 'Nog niemand heeft XP verdiend.',
                        textAlign: TextAlign.center,
                        style: AppTheme.body,
                      ),
                    )
                  else
                    RankingPodium(top: rows.take(3).toList()),
                  for (final row in list)
                    _RankingRow(key: row == mine ? _mine : null, entry: row),
                ],
              ),
            ),
          ),
        ),
        if (_pinned && mine != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ExcludeSemantics(child: _RankingRow(entry: mine)),
          ),
      ],
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({super.key, required this.entry});

  final RankingEntry entry;

  @override
  Widget build(BuildContext context) {
    final strong = TextStyle(
      fontFamily: AppTheme.sansFontName,
      fontSize: 14.5,
      fontWeight: FontWeight.w700,
      color: AppTheme.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Container(
      height: _rowHeight,
      padding: const EdgeInsets.only(left: 14, right: 20),
      decoration: BoxDecoration(
        color: entry.isMe
            ? Color.alphaBlend(AppTheme.tealTint, AppTheme.surface)
            : AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.rule)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            child: Text(
              '${entry.rank}',
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              style: strong.copyWith(color: AppTheme.inkMuted),
            ),
          ),
          const SizedBox(width: 14),
          RankingAvatar(name: entry.name, image: entry.image, size: 38),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: strong.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 14),
          Text(
            '${rankingPoints(entry.xp)} XP',
            style: entry.isMe
                ? strong.copyWith(color: AppTheme.tealStrong)
                : strong,
          ),
        ],
      ),
    );
  }
}
