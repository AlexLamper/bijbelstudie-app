import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../music/present/music_entry.dart';
import '../../music/present/music_player_controller.dart';
import '../../music/present/music_widgets.dart';
import '../../notes/present/note_row.dart';
import '../../notes/present/notes_providers.dart';
import '../../premium/present/pro_access_provider.dart';
import 'bible_providers.dart';
import 'book_download_button.dart';
import 'offline_library_sheet.dart';
import 'reader_settings_sheet.dart';
import '../../../i18n/i18n.dart';

enum _MoreAction { music, display, offlineLibrary, paywall, bookmarks, share }

/// "Meer" in the reader header: a small card right under the dots, in the
/// app's plain [PopupMenuButton] style, with 44px rows - music, offline,
/// bookmarks, share.
///
/// [child] is the header's own tool slot, so the dots line up with the other
/// tools in the row.
class ReaderMoreButton extends ConsumerWidget {
  const ReaderMoreButton({
    super.key,
    required this.location,
    required this.child,
    this.planMode = false,
  });

  final ReaderLocation location;
  final Widget child;

  /// The plan reader's menu: "Weergave" first (its bar has no "Aa"), and no
  /// "Bladwijzers", which would leave the plan for the Notities tab.
  final bool planMode;

  static const double rowHeight = 44;

  void _onSelected(BuildContext context, WidgetRef ref, _MoreAction action) {
    switch (action) {
      case _MoreAction.music:
        openMusic(context, ref);
      case _MoreAction.display:
        showReaderSettingsSheet(context, ref);
      case _MoreAction.offlineLibrary:
        showOfflineLibrarySheet(context);
      case _MoreAction.paywall:
        openOfflinePaywall(context, ref);
      case _MoreAction.bookmarks:
        ref.read(pendingNotesTabProvider.notifier).set(NotesTab.bookmarks);
        context.go('/notes');
      case _MoreAction.share:
        final reference = refLabel('${location.book} ${location.chapter}');
        shareRowText(context, text: '$reference\n${chapterLink(location)}', subject: reference);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);

    return PopupMenuButton<_MoreAction>(
      tooltip: tr('bible.reader_more_menu.meer'),
      color: AppTheme.surface,
      elevation: 12,
      shadowColor: const Color(0x66111827),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        side: BorderSide(color: AppTheme.rule),
      ),
      menuPadding: const EdgeInsets.symmetric(vertical: 6),
      constraints: const BoxConstraints(minWidth: 262, maxWidth: 262),
      position: PopupMenuPosition.under,
      onSelected: (action) => _onSelected(context, ref, action),
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: _MoreAction.music,
          height: rowHeight,
          child: _MusicRow(),
        ),
        if (planMode)
          PopupMenuItem(
            value: _MoreAction.display,
            height: rowHeight,
            child: _MenuRow(icon: LucideIcons.aLargeSmall, label: tr('bible.reader_more_menu.weergave')),
          ),
        _DownloadMenuItem(bookRef: BookRef(location.versionId, location.book)),
        if (!planMode)
          PopupMenuItem(
            value: _MoreAction.bookmarks,
            height: rowHeight,
            child: _MenuRow(icon: LucideIcons.bookmark, label: tr('bible.reader_more_menu.bladwijzers')),
          ),
        PopupMenuItem(
          value: _MoreAction.share,
          height: rowHeight,
          child: _MenuRow(icon: LucideIcons.share, label: tr('bible.reader_more_menu.hoofdstuk-delen')),
        ),
      ],
      child: child,
    );
  }
}

/// The website's reader at this chapter, in this translation - the same
/// `/lezen?book=&chapter=&version=` shape the dashboard's resume links use.
String chapterLink(ReaderLocation location) {
  return Uri.parse(AppConfig.baseUrl)
      .replace(
        path: '/lezen',
        queryParameters: {
          'book': location.book,
          'chapter': '${location.chapter}',
          'version': location.versionId,
        },
      )
      .toString();
}

/// "Downloaden voor offline": the current book of the current translation,
/// through the same [bookDownloadsProvider] the book picker uses.
///
/// Unlike the other rows it keeps the menu open when it starts a download, so
/// the row can show the progress; the download carries on if the menu is
/// closed. Once the book is complete it reads "Offline beschikbaar" and opens
/// the offline library, where it can be removed again. Without Pro it leads
/// to the paywall, like every other offline entry.
class _DownloadMenuItem extends PopupMenuItem<_MoreAction> {
  const _DownloadMenuItem({required this.bookRef})
      : super(child: null, height: ReaderMoreButton.rowHeight);

  final BookRef bookRef;

  @override
  PopupMenuItemState<_MoreAction, _DownloadMenuItem> createState() =>
      _DownloadMenuItemState();
}

class _DownloadMenuItemState extends PopupMenuItemState<_MoreAction, _DownloadMenuItem> {
  @override
  void handleTap() {
    final container = ProviderScope.containerOf(context, listen: false);
    final book = widget.bookRef;
    if (container.read(bookDownloadsProvider).containsKey(book)) return;

    final status = container.read(bookOfflineStatusProvider(book)).value;
    if (status?.isComplete ?? false) {
      Navigator.pop(context, _MoreAction.offlineLibrary);
      return;
    }
    if (!container.read(hasProProvider)) {
      Navigator.pop(context, _MoreAction.paywall);
      return;
    }

    final chapters = container.read(bibleChaptersProvider(book)).value ?? const <int>[];
    if (chapters.isEmpty) return;
    // Only what is not on disk yet, as the book picker's button does.
    final stored = status?.stored ?? const <int>[];
    final missing = chapters.where((c) => !stored.contains(c)).toList();
    runBookDownload(
      ScaffoldMessenger.maybeOf(context),
      container.read(bookDownloadsProvider.notifier),
      book,
      missing.isEmpty ? chapters : missing,
    );
  }

  @override
  Widget buildChild() => _DownloadRow(bookRef: widget.bookRef);
}

class _DownloadRow extends ConsumerWidget {
  const _DownloadRow({required this.bookRef});

  final BookRef bookRef;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    // Watched so the chapter list is loaded by the time the row is tapped.
    ref.watch(bibleChaptersProvider(bookRef));
    final progress = ref.watch(bookDownloadsProvider)[bookRef];
    final complete = ref.watch(bookOfflineStatusProvider(bookRef)).value?.isComplete ?? false;

    if (progress != null) {
      return _MenuRow(
        icon: LucideIcons.download,
        label: tr('bible.reader_more_menu.van-hoofdstukken', {'done': progress.done, 'total': progress.total}),
        progress: progress.fraction,
      );
    }
    if (complete) {
      return _MenuRow(
        icon: LucideIcons.check,
        label: tr('bible.reader_more_menu.offline-beschikbaar'),
        iconColor: AppTheme.tealStrong,
      );
    }
    return _MenuRow(icon: LucideIcons.download, label: tr('bible.reader_more_menu.downloaden-voor-offline'));
  }
}

/// "Achtergrondmuziek": opens the music list, or the music menu while something
/// plays - and wears the teal icon for as long as it does, as the note in the
/// header's tool row used to.
class _MusicRow extends ConsumerWidget {
  const _MusicRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final playing = ref.watch(musicPlayerProvider.select((s) => s.isPlaying));
    return _MenuRow(
      icon: MusicIcons.note,
      iconColor: playing ? AppTheme.tealStrong : null,
      label: tr('bible.reader_more_menu.achtergrondmuziek'),
    );
  }
}

/// Icon and label, in the menu's own text style. With [progress], a thin bar
/// under the label, as the book picker's download shows it.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    this.iconColor,
    this.progress,
  });

  final String icon;
  final String label;
  final Color? iconColor;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final progress = this.progress;

    final words = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: AppTheme.sansFontName,
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: AppTheme.ink,
      ),
    );
    return Row(
      children: [
        LucideIcon(icon, size: 20, color: iconColor ?? AppTheme.inkMuted),
        const SizedBox(width: 14),
        Expanded(
          child: progress == null
              ? words
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    words,
                    const SizedBox(height: 5),
                    ReaderDownloadBar(value: progress, height: 4),
                  ],
                ),
        ),
      ],
    );
  }
}
