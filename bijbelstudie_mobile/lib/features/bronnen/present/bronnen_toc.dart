import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/press_down.dart';
import '../../bible/present/reader_kit.dart';
import '../domain/bronnen_models.dart';
import '../../../i18n/i18n.dart';

/// The table of contents of a work: a compact grid of numbers when every
/// section is numbered and there are many (52 zondagen), otherwise a list with
/// the section titles (the three algemene belijdenissen, the formulieren).
class BronToc extends StatelessWidget {
  const BronToc({super.key, required this.sections, required this.onOpen, this.currentId});

  final List<BronSectionHead> sections;
  final ValueChanged<String> onOpen;
  final String? currentId;

  static bool usesGrid(List<BronSectionHead> sections) =>
      sections.length > 8 && sections.every((s) => s.number != null);

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    if (usesGrid(sections)) return _grid(context);
    return RuleGrid(
      children: [
        for (final s in sections)
          RuleListTile(
            showRule: false,
            onTap: () => onOpen(s.id),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.label,
                        style: AppTheme.body.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                          color: s.id == currentId ? AppTheme.tealStrong : AppTheme.ink,
                        ),
                      ),
                      if (s.title != null)
                        Text(
                          s.title!,
                          style: AppTheme.small,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                LucideIcon(LucideIcons.chevronRight, size: 18, color: AppTheme.inkFaint),
              ],
            ),
          ),
      ],
    );
  }

  Widget _grid(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        // As many 44-point cells as fit, stretched to fill the row exactly.
        final perRow = ((constraints.maxWidth + gap) / (44 + gap)).floor().clamp(4, 12);
        final cell = (constraints.maxWidth - gap * (perRow - 1)) / perRow;
        return Wrap(
          spacing: gap,
          // Each cell brings the 3 points of its own edge.
          runSpacing: gap,
          children: [
            for (final s in sections)
              _NumberCell(
                size: cell,
                number: s.number!,
                label: s.title == null ? s.label : '${s.label}, ${s.title}',
                current: s.id == currentId,
                onTap: () => onOpen(s.id),
              ),
          ],
        );
      },
    );
  }
}

class _NumberCell extends StatelessWidget {
  const _NumberCell({
    required this.size,
    required this.number,
    required this.label,
    required this.current,
    required this.onTap,
  });

  final double size;
  final int number;
  final String label;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.radiusMd);
    final line = current ? AppTheme.lightTeal : AppTheme.rule;
    return Semantics(
      button: true,
      selected: current,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        width: size,
        child: PressDown(
          depth: 3,
          pressedScale: 1,
          radius: radius,
          edge: line,
          onTap: AppHaptics.tap(onTap),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: current ? AppTheme.tealTint : AppTheme.surface,
              borderRadius: radius,
              border: Border.all(color: line),
            ),
            child: Text(
              '$number',
              style: AppTheme.body.copyWith(
                fontWeight: FontWeight.w700,
                color: current ? AppTheme.tealStrong : AppTheme.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The contents as a bottom sheet, from the reader's header.
Future<String?> showBronTocSheet(
  BuildContext context, {
  required String title,
  required List<BronSectionHead> sections,
  String? currentId,
}) {
  return showReaderSheet<String>(
    context: context,
    builder: (sheetContext) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * .86),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReaderSheetHeader(title: tr('bronnen.bronnen_toc.inhoud', {'title': title})),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                6,
                20,
                24 + MediaQuery.paddingOf(sheetContext).bottom,
              ),
              child: BronToc(
                sections: sections,
                currentId: currentId,
                onOpen: (id) => Navigator.of(sheetContext).pop(id),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
