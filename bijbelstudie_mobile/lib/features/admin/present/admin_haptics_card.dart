import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/haptics.dart';

/// Tries the three ways an iPhone can vibrate, one button each, and shows what
/// the phone reports. A vibration cannot be tested without a phone in the hand.
class AdminHapticsCard extends StatefulWidget {
  const AdminHapticsCard({super.key});

  @override
  State<AdminHapticsCard> createState() => _AdminHapticsCardState();
}

class _AdminHapticsCardState extends State<AdminHapticsCard> {
  static const _routes = [
    ('1. Tik van de app', 'testCore'),
    ('2. Tik van iOS', 'testSystem'),
    ('3. Lange tril', 'testVibrate'),
  ];

  String? _report;

  Future<void> _run(String label, String route) async {
    final report = await Haptics.test(route);
    if (mounted) setState(() => _report = '$label\n$report');
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Tik op elke knop en let op welke je voelt.',
            style: AppTheme.caption,
          ),
          const SizedBox(height: 12),
          for (final (label, route) in _routes) ...[
            // A plain button: the app's own would tick by itself.
            OutlinedButton(
              onPressed: () => _run(label, route),
              child: Text(label),
            ),
            const SizedBox(height: 8),
          ],
          if (_report case final report?) Text(report, style: AppTheme.caption),
        ],
      ),
    );
  }
}
