import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../../i18n/i18n.dart';

/// The one header every main screen (Start, Studies, Notities, Profiel) shares,
/// so the title size, the 20 inset, the subtitle and the hairline cannot drift
/// apart again.
///
/// Layout, top to bottom: the title row (title, optional [titleSuffix], optional
/// baseline-aligned [meta], optional [trailing] actions), the [subtitle], then
/// whatever the screen hangs under it as [below]; a 1px hairline closes it.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.meta,
    this.trailing,
    this.titleSuffix,
    this.below,
    this.hairline = false,
    this.onBack,
    this.surface = false,
    this.topInset = 0,
    this.topPadding = defaultTopPadding,
    this.bottomPadding = 8,
    this.titleMaxLines = 1,
    this.titleOneLine = false,
  });

  /// Top padding every screen uses, below any [topInset], unless it asks for
  /// its own [topPadding].
  static const double defaultTopPadding = 14;

  /// Left and right inset, shared by the title, the subtitle and [below].
  static const double horizontalInset = 20;

  /// The subtitle / meta size: a notch under `caption`, in `inkFaint`.
  static const double metaFontSize = 12.5;

  static const double titleSize = 22;

  /// The smaller title and subtitle of a [titleOneLine] header.
  static const double oneLineTitleSize = 17.5;
  static const double oneLineSubtitleSize = 11.5;

  final String title;

  /// A line directly under the title.
  final String? subtitle;

  /// Short text on the right of the title row, on the title's baseline.
  final String? meta;

  /// Actions on the right of the title row, centred on it.
  final Widget? trailing;

  /// Sits right after the title (a rename button, say).
  final Widget? titleSuffix;

  /// Full-width content under the subtitle. It brings its own horizontal inset
  /// (tabs, say) or is wrapped by the caller.
  final Widget? below;

  /// The 1px rule under the header.
  final bool hairline;

  /// Given: a chevron in front of the title.
  final VoidCallback? onBack;

  /// White instead of the page ground.
  final bool surface;

  /// Extra top space, for a header that paints under the status bar.
  final double topInset;

  /// Space above the title, below any [topInset].
  final double topPadding;

  /// Space under the last line when there is no [below]; a [below] owns it.
  final double bottomPadding;

  final int titleMaxLines;

  /// The compact header beside [trailing]: a smaller title and subtitle, and a
  /// title too long for the room (a long name, large text) shrinks instead of
  /// wrapping.
  final bool titleOneLine;

  /// The subtitle / meta style, public so a screen can match it.
  static TextStyle get metaStyle => AppTheme.caption.copyWith(
        fontSize: metaFontSize,
        color: AppTheme.inkFaint,
      );

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;

    final titleText = Semantics(
      header: true,
      child: titleOneLine
          ? FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                style: AppTheme.displaySmall.copyWith(fontSize: oneLineTitleSize),
                maxLines: 1,
                softWrap: false,
              ),
            )
          : Text(
              title,
              style: AppTheme.displaySmall.copyWith(
                fontSize: titleSize,
                letterSpacing: -0.4,
              ),
              maxLines: titleMaxLines,
              overflow: TextOverflow.ellipsis,
            ),
    );

    final titleChildren = <Widget>[
      if (onBack != null)
        Transform.translate(
          offset: const Offset(-10, 0),
          child: IconButton(
            tooltip: tr('core.ui.page_header.terug'),
            onPressed: onBack,
            constraints: const BoxConstraints.tightFor(width: 40, height: 40),
            padding: EdgeInsets.zero,
            icon: Icon(Icons.chevron_left_rounded, size: 28, color: AppTheme.inkMuted),
          ),
        ),
      Flexible(child: titleText),
      if (titleSuffix != null) ...[
        const SizedBox(width: 8),
        titleSuffix!,
      ],
    ];

    // With a subtitle under it, the actions belong beside the whole text
    // block rather than on the title line alone. A 44 tall button centred on a
    // 26 tall line hangs above it, which is what made the Start tab's
    // vriendenkring button and streak pill read as sitting higher than the
    // greeting they stand next to. Title + 2 + subtitle is 44 too, so centred
    // on the block their top and bottom edges land on the greeting's top and
    // the date's bottom.
    final alongsideBlock = trailing != null && subtitle != null && meta == null;

    final Widget row;
    if (meta != null) {
      // Baseline alignment, not box-bottom: the sizes differ and the eye sees
      // the drop.
      row = Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(child: Row(children: titleChildren)),
          const SizedBox(width: 12),
          Text(meta!, style: metaStyle),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      );
    } else {
      row = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: Row(children: titleChildren)),
          if (trailing != null && !alongsideBlock) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      );
    }

    Widget textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        row,
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: titleOneLine
                ? metaStyle.copyWith(fontSize: oneLineSubtitleSize)
                : metaStyle,
          ),
        ],
      ],
    );

    if (alongsideBlock) {
      textBlock = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: textBlock),
          SizedBox(width: titleOneLine ? 8 : 12),
          trailing!,
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: surface ? scheme.surface : Colors.transparent,
        border: hairline
            ? Border(bottom: BorderSide(color: scheme.outline))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalInset,
              topPadding + topInset,
              titleOneLine ? 16 : horizontalInset,
              below == null ? bottomPadding : 0,
            ),
            child: textBlock,
          ),
          if (below != null) below!,
        ],
      ),
    );
  }
}
