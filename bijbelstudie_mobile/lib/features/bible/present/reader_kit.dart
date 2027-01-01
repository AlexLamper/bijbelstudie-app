import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/press_down.dart';
import '../../learn/present/path_art/art_for.dart';
import '../../learn/present/path_art/path_art.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../../../i18n/i18n.dart';

// The small parts the Bijbel screen and every sheet that opens from it share:
// the reader, its pickers, the verse sheet, commentary, cross-references,
// music and the assistant.

/// `.icon-btn`: a bare 40x40 glyph with a 44px tap height.
class ReaderIconButton extends StatelessWidget {
  const ReaderIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 20,
    this.color,
    this.strokeWidth = 2,
  }) : glyph = null;

  /// "Aa": drawn as text, no icon says it.
  const ReaderIconButton.glyph({
    super.key,
    required String this.glyph,
    required this.tooltip,
    required this.onTap,
  }) : icon = null,
       size = 16,
       color = null,
       strokeWidth = 2;

  static const double width = 40;
  static const double height = 44;

  final String? icon;
  final String? glyph;
  final String tooltip;
  final VoidCallback? onTap;
  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final ink = color ?? AppTheme.inkMuted;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: tooltip,
        excludeSemantics: true,
        child: InkResponse(
          onTap: AppHaptics.tap(onTap),
          radius: 20,
          child: SizedBox(
            width: width,
            height: height,
            child: Center(
              child: glyph != null
                  ? Text(
                      glyph!,
                      maxLines: 1,
                      softWrap: false,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontFamily: AppTheme.sansFontName,
                        fontSize: size,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        height: 1,
                        color: ink,
                      ),
                    )
                  : LucideIcon(icon!, size: size, color: ink, strokeWidth: strokeWidth),
            ),
          ),
        ),
      ),
    );
  }
}

/// A raised white button that opens a list of choices: the chevron says so.
/// [code] is the short name that is never cut, [label] gives way.
class ReaderPickerButton extends StatelessWidget {
  const ReaderPickerButton({
    super.key,
    this.icon,
    this.code,
    this.label,
    required this.semanticLabel,
    required this.onTap,
    this.height = 44,
    this.expand = false,
  });

  final String? icon;
  final String? code;
  final String? label;
  final String semanticLabel;
  final VoidCallback? onTap;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final small = height < 44;
    final radius = BorderRadius.circular(small ? 10 : 12);
    final code = this.code;
    final label = this.label;
    final name = label == null
        ? null
        : Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTheme.sansFontName,
              fontSize: small ? 13.5 : 14.5,
              fontWeight: code == null ? FontWeight.w700 : FontWeight.w500,
              height: 1.2,
              color: code == null ? AppTheme.ink : AppTheme.inkMuted,
            ),
          );
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel,
      excludeSemantics: true,
      child: PressDown(
        enabled: onTap != null,
        depth: small ? 3 : 4,
        radius: radius,
        edge: AppTheme.ruleStrong,
        onTap: AppHaptics.tap(onTap),
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: radius,
            border: Border.all(color: AppTheme.ruleStrong),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (icon != null) ...[
                LucideIcon(icon!, size: 17, color: AppTheme.teal),
                const SizedBox(width: 8),
              ],
              if (code != null) ...[
                Text(
                  code,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: AppTheme.sansFontName,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: AppTheme.tealStrong,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (name != null) expand ? Expanded(child: name) : Flexible(child: name),
              SizedBox(width: small ? 6 : 8),
              LucideIcon(
                LucideIcons.chevronDown,
                size: small ? 14 : 16,
                color: AppTheme.inkMuted,
                strokeWidth: 2.4,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.tag.teal`, and with [pro] `.tag.pro`: green, never gold.
class ReaderTag extends StatelessWidget {
  const ReaderTag(this.text, {super.key, this.pro = false});

  final String text;
  final bool pro;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 22),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: pro ? AppTheme.tealFill : AppTheme.tealTint,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            text,
            style: TextStyle(
              fontFamily: AppTheme.sansFontName,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              height: 1.4,
              color: pro ? Colors.white : AppTheme.tealStrong,
            ),
          ),
        ],
      ),
    );
  }
}

/// `.sheet`: the one bottom sheet of the Bijbel screen.
Future<T?> showReaderSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool useSafeArea = false,
}) {
  final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: useSafeArea,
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

/// `.grab`: 38x5, 12 from the top of the sheet.
class ReaderSheetGrab extends StatelessWidget {
  const ReaderSheetGrab({super.key});

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Center(
      child: Container(
        width: 38,
        height: 5,
        margin: const EdgeInsets.only(top: 12, bottom: 14),
        decoration: BoxDecoration(
          color: AppTheme.ruleStrong,
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        ),
      ),
    );
  }
}

/// The head of a sheet: handle, title, whatever sits beside it, and the X.
class ReaderSheetHeader extends StatelessWidget {
  const ReaderSheetHeader({
    super.key,
    required this.title,
    this.beside,
    this.trailing,
    this.titleWidget,
  });

  final String title;

  /// Right behind the title, such as the "PRO" tag.
  final Widget? beside;

  /// Before the X.
  final Widget? trailing;

  /// Stands in for the title, such as a search field.
  final Widget? titleWidget;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ReaderSheetGrab(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
          child: Transform.translate(
            offset: const Offset(0, -4),
            child: Row(
              children: [
                Expanded(
                  child:
                      titleWidget ??
                      Row(
                        children: [
                          Flexible(
                            child: Semantics(
                              header: true,
                              child: Text(title, style: AppTheme.h2),
                            ),
                          ),
                          if (beside != null) ...[const SizedBox(width: 10), beside!],
                        ],
                      ),
                ),
                ?trailing,
                ReaderIconButton(
                  icon: LucideIcons.x,
                  tooltip: tr('bible.reader_kit.sluiten'),
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A sheet that is as tall as what is in it, up to most of the screen.
class ReaderSheetBody extends StatelessWidget {
  const ReaderSheetBody({
    super.key,
    required this.title,
    required this.children,
    this.beside,
  });

  final String title;
  final Widget? beside;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReaderSheetHeader(title: title, beside: beside),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                0,
                20,
                24 + MediaQueryData.fromView(View.of(context)).padding.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One line of a menu or sheet: icon, words, and something at the end.
class ReaderSheetRow extends StatelessWidget {
  const ReaderSheetRow({
    super.key,
    this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    this.ruled = true,
    this.minHeight = 48,
  });

  final String? icon;
  final String label;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool ruled;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: AppHaptics.tap(onTap),
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            border: Border(
              bottom: ruled ? BorderSide(color: AppTheme.rule) : BorderSide.none,
            ),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                LucideIcon(icon!, size: 20, color: AppTheme.inkMuted),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppTheme.sansFontName,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

/// The drawing under a chapter: the scene that belongs to it, or an open book.
String chapterDrawing(String book, int chapter) {
  final choice = artForChapter(book, chapter);
  if (choice != null && choice.specific > 0) return choice.names.first;
  return openBookDrawing;
}

String get openBookDrawing => artPainters.containsKey('bookOpen') ? 'bookOpen' : 'wisdom';

/// A drawing with a title, a line and perhaps a button: nothing here, or not
/// loaded. [asleep] draws it grey and still.
class ReaderEmptyState extends StatelessWidget {
  const ReaderEmptyState({
    super.key,
    this.drawing,
    required this.title,
    this.description,
    this.action,
    this.asleep = true,
    this.size = 112,
  });

  final String? drawing;
  final String title;
  final String? description;
  final Widget? action;
  final bool asleep;
  final double size;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ArtPicture(drawing ?? openBookDrawing, size: size, awake: !asleep),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: AppTheme.h2),
            if (description != null) ...[
              const SizedBox(height: 6),
              Text(description!, textAlign: TextAlign.center, style: AppTheme.body),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

/// A button with a Lucide glyph in front, in the colour of its words.
class ReaderButton extends StatelessWidget {
  const ReaderButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = AppButtonKind.primary,
    this.small = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final AppButtonKind kind;
  final bool small;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final ink = switch (kind) {
      AppButtonKind.primary || AppButtonKind.ok || AppButtonKind.bad => Colors.white,
      AppButtonKind.secondary => AppTheme.ink,
      AppButtonKind.danger => AppTheme.danger,
      AppButtonKind.text => AppTheme.tealStrong,
      AppButtonKind.off => AppTheme.inkFaint,
    };
    return AppButton(
      label: label,
      onPressed: onPressed,
      kind: kind,
      size: small ? AppButtonSize.small : AppButtonSize.medium,
      expand: expand,
      leadingWidget: icon == null
          ? null
          : LucideIcon(icon!, size: small ? 15 : 18, color: ink),
    );
  }
}
