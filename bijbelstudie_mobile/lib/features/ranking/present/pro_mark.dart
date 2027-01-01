import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../i18n/i18n.dart';

/// The small "PRO" beside a name on the Ranglijst, raised to the top of the
/// text. The reader's own row is tinted already, so there the plate is the
/// plain surface. The twin of the website's ProMark.tsx.
class ProMark extends StatelessWidget {
  const ProMark({super.key, this.mine = false, this.raise = 4});

  final bool mine;
  final double raise;

  @override
  Widget build(BuildContext context) => Transform.translate(
        offset: Offset(0, -raise),
        child: Container(
          height: 15,
          padding: const EdgeInsets.symmetric(horizontal: 4.5),
          decoration: BoxDecoration(
            color: mine ? AppTheme.surface : AppTheme.tealTint,
            borderRadius: BorderRadius.circular(4.5),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              tr('ranking.pro_mark.pro'),
              semanticsLabel: tr('ranking.pro_mark.heeft-pro'),
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontFamily: AppTheme.sansFontName,
                fontSize: 9,
                height: 1,
                letterSpacing: .4,
                fontWeight: FontWeight.w700,
                color: AppTheme.tealStrong,
              ),
            ),
          ),
        ),
      );
}
