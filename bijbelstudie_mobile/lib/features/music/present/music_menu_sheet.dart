import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/press_down.dart';
import '../../bible/present/reader_kit.dart';
import '../data/music_tracks.dart';
import '../domain/music_models.dart';
import 'music_player_controller.dart';
import 'music_widgets.dart';
import '../../../i18n/i18n.dart';

/// The music menu: what is playing, stop / previous / play-pause / next /
/// sleep timer, volume, the three playlists and the tracks of this one.
Future<void> showMusicMenuSheet(BuildContext context) {
  return showMusicSheet<void>(context, (_) => const _MusicMenuSheet());
}

class _MusicMenuSheet extends ConsumerWidget {
  const _MusicMenuSheet();

  static String _status(MusicState state) {
    if (state.paused) return tr('music.music_menu_sheet.gepauzeerd');
    final minutes = state.timerMinutes;
    if (minutes != null) return tr('music.music_menu_sheet.stopt-na-min', {'minutes': minutes});
    return tr('music.music_menu_sheet.speelt-door');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final state = ref.watch(musicPlayerProvider);
    final controller = ref.read(musicPlayerProvider.notifier);
    final track = kMusicTracks[state.trackIndex];
    final playlist = musicPlaylist(track.category);

    // The session can end under the open sheet - the sleep timer runs out.
    // Only while this sheet is the top route: the Stop button pops first, and
    // must not have this pop a second route behind it.
    ref.listen(musicPlayerProvider.select((s) => s.isPlaying), (was, now) {
      if (was == true && !now && (ModalRoute.of(context)?.isCurrent ?? false)) {
        Navigator.of(context).pop();
      }
    });

    final label = AppTheme.small.copyWith(fontWeight: FontWeight.w600, height: 1.2);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ReaderSheetGrab(),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 20, 0),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _IconTap(
                          semantics: tr('music.music_menu_sheet.sluiten'),
                          onTap: () => Navigator.of(context).pop(),
                          child: LucideIcon(
                            LucideIcons.chevronDown,
                            size: 22,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        tr('music.music_menu_sheet.achtergrondmuziek'),
                        textAlign: TextAlign.center,
                        style: AppTheme.eyebrow.copyWith(color: AppTheme.inkMuted),
                      ),
                    ),
                    // As wide as the chevron's slot, so the title is centred on
                    // the sheet rather than on what is left of the row.
                    const SizedBox(
                      width: 44,
                      child: OverflowBox(
                        maxWidth: 80,
                        fit: OverflowBoxFit.deferToChild,
                        alignment: Alignment.centerRight,
                        child: MusicProBadge(),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                child: Column(
                  children: [
                    const SizedBox(height: 18),
                    Container(
                      width: 112,
                      height: 112,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: musicTileFill(track.category),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: AppTheme.teal.withValues(alpha: 0.06), spreadRadius: 10),
                          BoxShadow(color: AppTheme.teal.withValues(alpha: 0.03), spreadRadius: 22),
                        ],
                      ),
                      child: LucideIcon(
                        track.category.iconPaths,
                        size: 42,
                        color: musicTileInk(track.category),
                        strokeWidth: 1.6,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      track.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTheme.sansFontName,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${track.artist} · ${_status(state)}',
                      textAlign: TextAlign.center,
                      style: AppTheme.meta,
                    ),
                    if (state.offline) ...[
                      const SizedBox(height: 6),
                      Text(
                        tr('music.music_menu_sheet.geen-verbinding-zonder-internet-speelt-alleen'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppTheme.sansFontName,
                          fontSize: 12,
                          height: 1.4,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SideControl(
                          semantics: tr('music.music_menu_sheet.muziek-stoppen'),
                          icon: LucideIcon(MusicIcons.stop, size: 22, color: AppTheme.danger),
                          label: Text(
                            tr('music.music_menu_sheet.stop'),
                            style: label.copyWith(color: AppTheme.danger),
                          ),
                          onTap: () {
                            AppHaptics.light();
                            Navigator.of(context).pop();
                            controller.stop();
                          },
                        ),
                        const SizedBox(width: 4),
                        _SkipButton(
                          semantics: tr('music.music_menu_sheet.vorige'),
                          icon: MusicIcons.skipBack,
                          onTap: controller.previous,
                        ),
                        const SizedBox(width: 8),
                        Semantics(
                          button: true,
                          label: state.paused ? tr('music.music_menu_sheet.afspelen') : tr('music.music_menu_sheet.pauzeren'),
                          excludeSemantics: true,
                          child: PressDown(
                            depth: 6,
                            radius: BorderRadius.circular(32),
                            edge: AppTheme.tealEdge,
                            onTap: () {
                              AppHaptics.light();
                              controller.togglePause();
                            },
                            child: Container(
                              width: 64,
                              height: 59,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppTheme.lightTeal,
                                borderRadius: BorderRadius.circular(32),
                              ),
                              child: LucideIcon(
                                state.paused ? MusicIcons.play : MusicIcons.pause,
                                size: 24,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _SkipButton(
                          semantics: tr('music.music_menu_sheet.volgende'),
                          icon: MusicIcons.skipForward,
                          onTap: controller.next,
                        ),
                        const SizedBox(width: 4),
                        _SideControl(
                          semantics: state.timerMinutes == null
                              ? tr('music.music_menu_sheet.slaaptimer-uit')
                              : tr('music.music_menu_sheet.slaaptimer-minuten', {'timerMinutes': state.timerMinutes}),
                          icon: LucideIcon(LucideIcons.timer, size: 20, color: AppTheme.inkSoft),
                          label: Text(
                            state.timerMinutes == null ? tr('music.music_menu_sheet.timer') : tr('music.music_menu_sheet.min', {'timerMinutes': state.timerMinutes}),
                            style: label,
                          ),
                          onTap: () {
                            AppHaptics.selection();
                            controller.cycleTimer();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        LucideIcon(LucideIcons.volume1, size: 20, color: AppTheme.inkMuted),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              activeTrackColor: AppTheme.teal,
                              inactiveTrackColor: AppTheme.rule,
                              thumbColor: AppTheme.teal,
                              overlayColor: AppTheme.teal.withValues(alpha: 0.12),
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                            ),
                            child: Slider(
                              value: state.volume,
                              semanticFormatterCallback: (v) =>
                                  tr('music.music_menu_sheet.volume-procent', {'v': (v * 100).round()}),
                              onChanged: controller.setVolume,
                            ),
                          ),
                        ),
                        LucideIcon(LucideIcons.volume2, size: 20, color: AppTheme.inkMuted),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // The playlists. Another one starts from its first track.
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppTheme.paperSunken,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(color: AppTheme.rule),
                      ),
                      child: Row(
                        children: [
                          for (final category in MusicCategory.values)
                            Expanded(
                              child: _PlaylistChip(
                                category: category,
                                selected: category == track.category,
                                onTap: () {
                                  if (category == track.category) return;
                                  AppHaptics.selection();
                                  controller.select(musicPlaylist(category).first);
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final (n, i) in playlist.indexed)
                      _PlaylistRow(
                        number: n + 1,
                        track: kMusicTracks[i],
                        current: i == state.trackIndex,
                        onTap: () {
                          AppHaptics.selection();
                          controller.select(i);
                        },
                      ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vorige and Volgende: a bare glyph on a 48x60 target, centred on the play
/// button beside it.
class _SkipButton extends StatelessWidget {
  const _SkipButton({required this.semantics, required this.icon, required this.onTap});

  final String semantics;
  final String icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: Pressable(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            AppHaptics.light();
            onTap();
          },
          child: SizedBox(
            width: 48,
            height: 60,
            child: Center(
              child: LucideIcon(icon, size: 22, color: AppTheme.ink, strokeWidth: 2.2),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconTap extends StatelessWidget {
  const _IconTap({required this.semantics, required this.onTap, required this.child});

  final String semantics;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(width: 40, height: 40, child: Center(child: child)),
      ),
    );
  }
}

/// Stop and Timer: a 48x48 rounded square over a small label.
class _SideControl extends StatelessWidget {
  const _SideControl({
    required this.semantics,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final String semantics;
  final Widget icon;
  final Widget label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: SizedBox(
        width: 60,
        child: Column(
          children: [
            const SizedBox(height: 6),
            PressDown(
              depth: 3,
              radius: BorderRadius.circular(14),
              edge: AppTheme.ruleStrong,
              onTap: onTap,
              child: Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  border: Border.all(color: AppTheme.ruleStrong),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: icon,
              ),
            ),
            const SizedBox(height: 5),
            label,
          ],
        ),
      ),
    );
  }
}

class _PlaylistChip extends StatelessWidget {
  const _PlaylistChip({required this.category, required this.selected, required this.onTap});

  final MusicCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final ink = selected ? AppTheme.ink : AppTheme.inkMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: tr('music.music_menu_sheet.lijst', {'label': category.label}),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppTheme.surface : null,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x1F111827),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              LucideIcon(category.iconPaths, size: 15, color: ink, strokeWidth: 1.8),
              const SizedBox(width: 7),
              Text(
                category.label,
                style: TextStyle(
                  fontFamily: AppTheme.sansFontName,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One track of the playing list: its number, or a note while it plays.
class _PlaylistRow extends StatelessWidget {
  const _PlaylistRow({
    required this.number,
    required this.track,
    required this.current,
    required this.onTap,
  });

  final int number;
  final MusicTrack track;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      button: true,
      selected: current,
      label: '${track.title}, ${track.artist}${current ? tr('music.music_menu_sheet.speelt-nu') : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            border: Border(
              top: number == 1 ? BorderSide.none : BorderSide(color: AppTheme.rule),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: current
                    ? LucideIcon(MusicIcons.note, size: 15, color: AppTheme.teal)
                    : Text(
                        '$number',
                        style: TextStyle(
                          fontFamily: AppTheme.sansFontName,
                          fontSize: 13,
                          color: AppTheme.inkMuted,
                        ),
                      ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTheme.sansFontName,
                        fontSize: 14.5,
                        fontWeight: current ? FontWeight.w700 : FontWeight.w600,
                        color: current ? AppTheme.tealStrong : AppTheme.ink,
                      ),
                    ),
                    Text(
                      track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.small,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
