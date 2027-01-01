import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../bible/present/reader_kit.dart';
import '../domain/music_models.dart';
import '../../../i18n/i18n.dart';

/// The glyphs the music surfaces draw, on Lucide's 24x24 frame so they render
/// through [LucideIcon] like the tab bar's icons. Filled shapes carry their
/// own `fill`; the frame's default is a stroke.
abstract final class MusicIcons {
  static const note = '<path d="M9 18V6l10-2v12"/><circle cx="6.5" cy="18" r="2.5"/>'
      '<circle cx="16.5" cy="16" r="2.5"/>';
  static const play = '<path d="M8 5.5v13l10-6.5z" fill="currentColor" stroke="none"/>';
  static const pause =
      '<rect x="7" y="5.5" width="3.2" height="13" rx="1" fill="currentColor" stroke="none"/>'
      '<rect x="13.8" y="5.5" width="3.2" height="13" rx="1" fill="currentColor" stroke="none"/>';
  static const stop =
      '<rect x="6.5" y="6.5" width="11" height="11" rx="2.2" fill="currentColor" stroke="none"/>';
  static const skipBack = '<path d="M18 6.5v11l-8.5-5.5z" fill="currentColor" stroke="none"/>'
      '<path d="M7 6.5v11"/>';
  static const skipForward = '<path d="M6 6.5v11l8.5-5.5z" fill="currentColor" stroke="none"/>'
      '<path d="M17 6.5v11"/>';
  static const close = '<path d="M6 6l12 12M18 6 6 18"/>';
  static const chevronDown = '<path d="m6 9 6 6 6-6"/>';
  static const search = '<circle cx="10.5" cy="10.5" r="6.5"/><path d="m20 20-4.8-4.8"/>';
  static const clock = '<circle cx="12" cy="13" r="7"/><path d="M12 9.5V13l2.5 1.5M10 3h4"/>';
  static const volumeLow = '<path d="M4 9.5h3.5L12 5.5v13l-4.5-4H4z"/><path d="M15.5 9a4 4 0 0 1 0 6"/>';
  static const volumeHigh = '<path d="M4 9.5h3.5L12 5.5v13l-4.5-4H4z"/>'
      '<path d="M15.5 9a4 4 0 0 1 0 6"/><path d="M18.5 6.5a8 8 0 0 1 0 11"/>';
}

/// Lofi sits on teal, piano and organ on grey - in the picker's tiles, the
/// menu's big circle and nowhere else.
Color musicTileFill(MusicCategory category) =>
    category == MusicCategory.lofi ? AppTheme.tealTint : AppTheme.paperSunken;

Color musicTileInk(MusicCategory category) =>
    category == MusicCategory.lofi ? AppTheme.teal : AppTheme.inkSoft;

/// The green "PRO" tag in both sheet headers.
class MusicProBadge extends StatelessWidget {
  const MusicProBadge({super.key});

  @override
  Widget build(BuildContext context) => ReaderTag(tr('music.music_widgets.pro'), pro: true);
}

/// Opens one of the music sheets the same way: over the tab bar, in the look
/// of every other sheet.
Future<T?> showMusicSheet<T>(BuildContext context, WidgetBuilder builder) {
  final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: AppTheme.surface,
    barrierColor: const Color(0x80000000),
    clipBehavior: Clip.antiAlias,
    sheetAnimationStyle: AnimationStyle(
      duration: still ? Duration.zero : const Duration(milliseconds: 280),
      curve: const Cubic(.32, .72, 0, 1),
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusSheet)),
    ),
    builder: builder,
  );
}

/// Light shadow plus a 1px ring - the pill, the bubble and the stopped
/// message all float on it.
List<BoxShadow> musicFloatShadow({double blur = 20, double y = 6, double alpha = 0.14}) => [
  BoxShadow(
    color: const Color(0xFF111827).withValues(alpha: alpha),
    blurRadius: blur,
    offset: Offset(0, y),
  ),
];
