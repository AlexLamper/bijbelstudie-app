import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../bible/present/reader_kit.dart';
import '../../premium/data/reverse_trial_repository.dart';
import '../../premium/present/paywall_route.dart';
import '../../premium/present/pro_access_provider.dart';
import '../data/music_tracks.dart';
import '../domain/music_models.dart';
import 'music_player_controller.dart';
import 'music_widgets.dart';
import '../../../i18n/i18n.dart';

/// "Kies muziek": every track, searchable and filtered by playlist. A track
/// chosen here plays on into the rest of its playlist.
///
/// Open to everyone - a reader without Pro sees exactly what Pro offers. Only
/// pressing play is gated: the sheet closes and the paywall opens on the
/// price with "Achtergrondmuziek hoort bij Pro." above it.
Future<void> showMusicPickerSheet(BuildContext context) {
  return showMusicSheet<void>(context, (_) => const _MusicPickerSheet());
}

class _MusicPickerSheet extends ConsumerStatefulWidget {
  const _MusicPickerSheet();

  @override
  ConsumerState<_MusicPickerSheet> createState() => _MusicPickerSheetState();
}

class _MusicPickerSheetState extends ConsumerState<_MusicPickerSheet> {
  final _search = TextEditingController();
  /// Null is "Alles".
  MusicCategory? _filter;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<int> get _visible {
    final query = _search.text.trim().toLowerCase();
    return [
      for (var i = 0; i < kMusicTracks.length; i++)
        if (_matches(kMusicTracks[i], query)) i,
    ];
  }

  bool _matches(MusicTrack track, String query) {
    if (_filter != null && track.category != _filter) return false;
    if (query.isEmpty) return true;
    return track.title.toLowerCase().contains(query) ||
        track.subtitle.toLowerCase().contains(query);
  }

  Future<void> _pick(int index) async {
    AppHaptics.light();
    final hasPro = ref.read(hasProProvider);
    final trialPro = ref.read(isTrialProProvider);
    final allowance = ref.read(accountLimitsProvider).audioPerDay ?? 0;
    // Captured before the pop: the sheet's context and its ref are gone after it.
    final router = GoRouter.maybeOf(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final trackId = kMusicTracks[index].id;
    _search.clear();
    Navigator.of(context).pop();
    final trial = container.read(reverseTrialRepositoryProvider);
    if (!hasPro) {
      // After the reverse trial, audio as the personal limit keeps one track
      // a day (website and app together, decided by the server).
      if (allowance > 0) {
        final answer = await trial.claim('music', key: trackId);
        if (answer?.allowed ?? false) {
          container.read(musicPlayerProvider.notifier).play(index, single: true);
          return;
        }
      }
      // The play press is both the refusal and the way through, so it counts
      // as the hit and the click at once - the reader never sees a separate
      // prompt to click on.
      final analytics = container.read(analyticsProvider);
      analytics.track(AnalyticsEvents.paywallHit, {'surface': 'music'});
      analytics.track(AnalyticsEvents.paywallCtaClicked, {'surface': 'music'});
      openPaywallWith(router, gate: PaywallGate.music);
      return;
    }
    // During the reverse trial a track counts toward "muziek en voorlezen".
    if (trialPro) unawaited(trial.claim('music', key: trackId));
    container.read(musicPlayerProvider.notifier).play(index);
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final last = ref.watch(musicPlayerProvider.select((s) => s.lastTrackIndex));
    final hasPro = ref.watch(hasProProvider);
    // A personal audio allowance after the reverse trial: one track a day.
    final allowance = ref.watch(accountLimitsProvider.select((l) => l.audioPerDay ?? 0));
    final visible = _visible;
    final query = _search.text.trim();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReaderSheetHeader(title: tr('music.music_picker_sheet.kies-muziek'), beside: const MusicProBadge()),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    hasPro
                        ? tr('music.music_picker_sheet.piano-lofi-en-orgel-zonder-tekst')
                        : allowance > 0
                            ? tr('music.music_picker_sheet.piano-lofi-en-orgel-zonder-tekst-2', {'allowance': allowance, 'nummers': allowance == 1 ? tr('music.music_picker_sheet.nummer') : tr('music.music_picker_sheet.nummers')})
                            : tr('music.music_picker_sheet.piano-lofi-en-orgel-zonder-tekst-3'),
                    style: AppTheme.meta,
                  ),
                  const SizedBox(height: 12),
                  _SearchField(controller: _search, onChanged: () => setState(() {})),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (filter, label) in [
                        (null, tr('music.music_picker_sheet.alles')),
                        for (final c in MusicCategory.values) (c, c.label),
                      ])
                        AppFilterPill(
                          label: label,
                          selected: _filter == filter,
                          onTap: () {
                            if (_filter == filter) return;
                            setState(() => _filter = filter);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            ),
            Flexible(
              child: visible.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(20, 28, 20, 62),
                      child: Text(
                        tr('music.music_picker_sheet.niets-gevonden-voor', {'query': query}),
                        textAlign: TextAlign.center,
                        style: AppTheme.body,
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      padding: EdgeInsets.fromLTRB(
                        20,
                        0,
                        20,
                        34 + MediaQuery.paddingOf(context).bottom,
                      ),
                      children: [
                        for (final (n, i) in visible.indexed) ...[
                          // Under "Alles" the playlists get a heading each.
                          if (_filter == null &&
                              (n == 0 ||
                                  kMusicTracks[visible[n - 1]].category !=
                                      kMusicTracks[i].category))
                            _PlaylistHeading(kMusicTracks[i].category),
                          _TrackRow(
                            track: kMusicTracks[i],
                            isLast: last == i,
                            locked: !hasPro && allowance == 0,
                            onTap: () => _pick(i),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final style = TextStyle(
      fontFamily: AppTheme.sansFontName,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      color: AppTheme.ink,
    );
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.ruleStrong),
      ),
      child: Row(
        children: [
          LucideIcon(LucideIcons.search, size: 17, color: AppTheme.inkMuted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: (_) => onChanged(),
              textInputAction: TextInputAction.search,
              style: style,
              cursorColor: AppTheme.teal,
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: tr('music.music_picker_sheet.zoek-muziek'),
                hintStyle: style.copyWith(color: AppTheme.inkMuted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaylistHeading extends StatelessWidget {
  const _PlaylistHeading(this.category);

  final MusicCategory category;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(
        category.label.toUpperCase(),
        style: AppTheme.eyebrow.copyWith(color: AppTheme.inkMuted),
      ),
    );
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.track,
    required this.isLast,
    required this.locked,
    required this.onTap,
  });

  final MusicTrack track;
  final bool isLast;

  /// No Pro: the row still plays "play", but the press leads to the paywall.
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      button: true,
      label: '${track.title}, ${track.subtitle}${isLast ? tr('music.music_picker_sheet.laatst-gespeeld') : ''}. '
          '${locked ? tr('music.music_picker_sheet.hoort-bij-pro') : tr('music.music_picker_sheet.afspelen')}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: AppTheme.rule)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: musicTileFill(track.category),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                ),
                child: LucideIcon(
                  track.category.iconPaths,
                  size: 20,
                  color: musicTileInk(track.category),
                  strokeWidth: 1.8,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTheme.sansFontName,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                        if (isLast) ...[
                          const SizedBox(width: 8),
                          ReaderTag(tr('music.music_picker_sheet.laatst')),
                        ],
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      track.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.small,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.ruleStrong),
                ),
                child: locked
                    ? LucideIcon(LucideIcons.lock, size: 14, color: AppTheme.inkMuted)
                    : LucideIcon(MusicIcons.play, size: 14, color: AppTheme.inkSoft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
