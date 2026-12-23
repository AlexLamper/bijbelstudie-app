import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../data/admin_repository.dart';
import '../domain/admin_entities.dart';

/// Small shared pieces of the admin screen: Dutch number/date formatting, the
/// metric tiles, the day-series bar chart and the error state.
///
/// Formatting is hand-rolled rather than `intl`: the app does not depend on
/// that package, and the admin screen only needs `nl-NL` thousands separators
/// and short dates.

/// A count, or an em dash when the server could not read it. Null is
/// "unknown" - it must never render as 0, which reads as a real measurement.
String adminNumber(num? value) {
  if (value == null) return '-';
  final whole = value.round().abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write('.');
    buffer.write(whole[i]);
  }
  return buffer.toString();
}

/// A euro amount with two decimals, Dutch style: `€ 1.234,50`.
String adminEuro(double? value) {
  if (value == null) return '-';
  final cents = (value * 100).round();
  final euros = cents ~/ 100;
  final rest = (cents % 100).abs().toString().padLeft(2, '0');
  return '€ ${adminNumber(euros)},$rest';
}

/// A percentage with at most one decimal: `12,4%`.
String adminPercent(double? value) {
  if (value == null) return '-';
  final rounded = (value * 10).round() / 10;
  final text = rounded == rounded.roundToDouble()
      ? rounded.round().toString()
      : rounded.toStringAsFixed(1).replaceAll('.', ',');
  return '$text%';
}

const _months = [
  'jan',
  'feb',
  'mrt',
  'apr',
  'mei',
  'jun',
  'jul',
  'aug',
  'sep',
  'okt',
  'nov',
  'dec',
];

/// `3 mrt 2025`, or an em dash.
String adminDate(DateTime? date) {
  if (date == null) return '-';
  return '${date.day} ${_months[date.month - 1]} ${date.year}';
}

/// `3 mrt` - the axis label under the bar chart.
String adminShortDate(String isoDay) {
  final parsed = DateTime.tryParse(isoDay);
  if (parsed == null) return isoDay;
  return '${parsed.day} ${_months[parsed.month - 1]}';
}

/// `zojuist`, `4 min geleden`, `3 dagen geleden`, then a plain date - the same
/// ladder the website's recent-signups list uses.
String adminRelative(DateTime? date) {
  if (date == null) return '-';
  final minutes = DateTime.now().difference(date).inMinutes;
  if (minutes < 1) return 'zojuist';
  if (minutes < 60) return '$minutes min geleden';
  final hours = minutes ~/ 60;
  if (hours < 24) return '$hours u geleden';
  final days = hours ~/ 24;
  if (days < 30) return '$days ${days == 1 ? 'dag' : 'dagen'} geleden';
  return adminDate(date);
}

/// The plain card of the beheer: white, one line round it.
class AdminCard extends StatelessWidget {
  const AdminCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    this.color,
    this.borderColor,
  });

  /// The card around a run of rows, which bring their own height.
  const AdminCard.rows({super.key, required this.child})
    : padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      color = null,
      borderColor = null;

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Material(
      color: color ?? AppTheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor ?? AppTheme.rule),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// A section title with its line of explanation.
class AdminSection extends StatelessWidget {
  const AdminSection(this.title, {super.key, this.description});

  final String title;
  final String? description;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: AppTheme.h2)),
          if (description != null) ...[
            const SizedBox(height: 1),
            Text(description!, style: AppTheme.meta),
          ],
        ],
      ),
    );
  }
}

/// A labelled figure. [delta] is the small green line under the value.
class AdminMetricTile extends StatelessWidget {
  const AdminMetricTile({
    super.key,
    required this.label,
    required this.value,
    this.delta,
  });

  final String label;
  final String value;
  final String? delta;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AdminCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTheme.small),
          Text(
            value,
            style: AppTheme.h1.copyWith(
              height: 1.3,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (delta != null)
            Text(
              delta!,
              style: AppTheme.small.copyWith(
                color: AppTheme.tealStrong,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

/// Metric tiles two to a row, equally high.
class AdminMetricGrid extends StatelessWidget {
  const AdminMetricGrid({super.key, required this.tiles});

  final List<AdminMetricTile> tiles;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[i]),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// A label/value line inside a card - the funnel and billing rows.
class AdminStatRow extends StatelessWidget {
  const AdminStatRow({
    super.key,
    required this.label,
    required this.value,
    this.emphasis = false,
    this.showRule = true,
  });

  final String label;
  final String value;

  /// Paints the value in the warning colour - used for the figures that mean
  /// something is wrong (betaalproblemen, gemiste webhooks).
  final bool emphasis;

  final bool showRule;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: showRule
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: AppTheme.rule)),
            )
          : null,
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTheme.body)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTheme.body.copyWith(
                color: emphasis ? AppTheme.flame : AppTheme.ink,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum AdminTone { neutral, teal, ok, bad, pro }

/// The small status label.
class AdminTag extends StatelessWidget {
  const AdminTag(this.label, {super.key, this.tone = AdminTone.neutral});

  final String label;
  final AdminTone tone;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final (ground, ink) = switch (tone) {
      AdminTone.neutral => (AppTheme.paperSunken, AppTheme.inkSoft),
      AdminTone.teal => (AppTheme.tealTint, AppTheme.tealStrong),
      AdminTone.ok => (AppTheme.positiveTint, AppTheme.positiveInk),
      AdminTone.bad => (AppTheme.destructiveTint, AppTheme.danger),
      AdminTone.pro => (AppTheme.tealFill, Colors.white),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: ground,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: AppTheme.small.copyWith(
          fontSize: 11.5,
          height: 1.35,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      ),
    );
  }
}

/// The initial of an account in a plain circle.
class AdminAvatar extends StatelessWidget {
  const AdminAvatar(this.initial, {super.key, this.size = 36});

  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppTheme.lightTealStrong,
        shape: BoxShape.circle,
      ),
      child: Text(
        initial,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontFamily: AppTheme.sansFontName,
          fontSize: (size * .39).roundToDouble(),
          height: 1,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// A day-series as a line over a soft area, like the website's chart.
///
/// Only the first and last day are labelled: on a 90-day range there is no
/// room for more, and the total above the chart is what is actually read.
class AdminSeriesChart extends StatelessWidget {
  const AdminSeriesChart({super.key, required this.title, required this.series});

  final String title;
  final List<AdminSeriesPoint> series;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final total = series.fold<int>(0, (sum, point) => sum + point.count);
    final strong = AppTheme.body.copyWith(
      color: AppTheme.ink,
      fontWeight: FontWeight.w700,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AdminCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: strong)),
                Text(adminNumber(total), style: strong),
              ],
            ),
            const SizedBox(height: 8),
            if (series.isEmpty)
              Text('Geen data in deze periode.', style: AppTheme.meta)
            else ...[
              Semantics(
                label: '$title: ${adminNumber(total)} in totaal',
                child: SizedBox(
                  height: 70,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _SeriesPainter(
                      [for (final point in series) point.count],
                      AppTheme.teal,
                      AppTheme.tealTint,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(adminShortDate(series.first.date), style: AppTheme.small),
                  Text(adminShortDate(series.last.date), style: AppTheme.small),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SeriesPainter extends CustomPainter {
  const _SeriesPainter(this.counts, this.line, this.area);

  final List<int> counts;
  final Color line;
  final Color area;

  @override
  void paint(Canvas canvas, Size size) {
    final peak = counts.fold<int>(1, (max, c) => c > max ? c : max);
    final points = [
      for (var i = 0; i < counts.length; i++)
        Offset(
          counts.length == 1 ? 0 : size.width * i / (counts.length - 1),
          size.height - 2 - (size.height - 10) * counts[i] / peak,
        ),
    ];
    if (points.length == 1) points.add(Offset(size.width, points.first.dy));
    final path = Path()..addPolygon(points, false);
    final under = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(under, Paint()..color = area);
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SeriesPainter old) =>
      old.line != line || old.area != area || !listEquals(old.counts, counts);
}

/// What a failed admin call looks like. A 403 is terminal - the account is not
/// an admin - so it gets no retry button, only an explanation.
class AdminErrorState extends StatelessWidget {
  const AdminErrorState({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final forbidden = error is AdminException && (error as AdminException).isForbidden;
    final message = error is AdminException
        ? (error as AdminException).message
        : 'Er ging iets mis bij het laden. Probeer het opnieuw.';

    return AppEmptyState(
      icon: forbidden ? Icons.lock_outline : Icons.error_outline,
      title: forbidden ? 'Geen toegang' : 'Laden mislukt',
      description: message,
      action: forbidden
          ? null
          : AppButton(
              label: 'Opnieuw proberen',
              onPressed: onRetry,
              expand: false,
            ),
    );
  }
}
