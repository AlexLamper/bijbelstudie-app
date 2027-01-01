import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../domain/ranking.dart';
import 'pro_mark.dart';
import 'ranking_podium.dart';
import 'ranking_providers.dart';
import 'ranking_sheet.dart';
import '../../../i18n/i18n.dart';

const double _rowHeight = 60;

class RankingScreen extends ConsumerStatefulWidget {
  const RankingScreen({super.key});

  @override
  ConsumerState<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends ConsumerState<RankingScreen> {
  static final _ranking = rankingProvider(RankingPeriod.all);

  @override
  void initState() {
    super.initState();
    // The card on Start keeps the list alive; opening the list reads it anew.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(rankingProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final ranking = ref.watch(_ranking);
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(context),
            Container(height: 1, color: AppTheme.rule),
            Expanded(
              child: Material(
                color: AppTheme.paper,
                child: ranking.when(
                  skipError: true,
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, _) => _Message(
                    tr('ranking.ranking_screen.de-ranglijst-kon-niet-worden-geladen'),
                    onRetry: () => ref.invalidate(_ranking),
                  ),
                  data: (data) => data == null
                      ? _Message(tr('ranking.ranking_screen.de-ranglijst-is-nog-niet-beschikbaar'))
                      : _Board(
                          ranking: data,
                          onRefresh: () => ref.refresh(_ranking.future),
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
                label: tr('ranking.ranking_screen.terug'),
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
                    tr('ranking.ranking_screen.ranglijst'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.h1.copyWith(fontSize: 22, height: 1.2),
                  ),
                ),
              ),
              _IconButton(
                label: tr('ranking.ranking_screen.instellingen-van-de-ranglijst'),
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
                  label: tr('ranking.ranking_screen.probeer-opnieuw'),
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
    required this.ranking,
    required this.onRefresh,
  });

  final Ranking ranking;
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
                        tr('ranking.ranking_screen.nog-niemand-heeft-xp-verdiend'),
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
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    entry.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: strong.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                if (entry.pro) ...[
                  const SizedBox(width: 4),
                  ProMark(mine: entry.isMe),
                ],
              ],
            ),
          ),
          const SizedBox(width: 14),
          Text(
            tr('ranking.ranking_screen.xp', {'xp': rankingPoints(entry.xp)}),
            style: entry.isMe
                ? strong.copyWith(color: AppTheme.tealStrong)
                : strong,
          ),
        ],
      ),
    );
  }
}
