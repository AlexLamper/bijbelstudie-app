import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';

/// The way into the Bibliotheek (`/bronnen`) from Start: the belijdenissen,
/// the catechismus, the formulieren, de gebeden en de kerkorde.
///
/// It used to be one row in the Profiel sheet, two taps deep behind an icon
/// nobody opens looking for something to read, and the tab bar has room for
/// five tabs and no more. So it sits here instead, and the Profiel row stays
/// as a second way in.
///
/// Below the fold on purpose. Start is deliberately one compact card above the
/// tekst van de dag - the recommendations and the book map were moved off this
/// tab to keep the verse in view without scrolling - so this card goes under
/// "Je Bijbel", in the half of the screen the reader has to scroll to reach.
/// It is a Row rather than anything taller for the same reason.
///
/// It names no count: the works live behind `bronnenIndexProvider`, and Start
/// costs no request for them today.
class LibraryCard extends StatelessWidget {
  const LibraryCard({super.key});

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AppTile(
      onTap: () => context.go('/bronnen'),
      child: Row(
        children: [
          LucideIcon(LucideIcons.library, size: 22, color: AppTheme.inkMuted),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bibliotheek', style: AppTheme.h3),
                const SizedBox(height: 2),
                Text(
                  'Belijdenis, catechismus, formulieren en de kerkorde.',
                  style: AppTheme.small,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          LucideIcon(LucideIcons.chevronRight, size: 18, color: AppTheme.inkFaint),
        ],
      ),
    );
  }
}
