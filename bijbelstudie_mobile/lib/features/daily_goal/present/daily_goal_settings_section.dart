import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../auth/present/auth_controller.dart';
import '../../settings/present/settings_controls.dart';
import 'daily_goal_providers.dart';
import 'daily_goal_sheet.dart';
import '../../../i18n/i18n.dart';

/// Instellingen: the daily goal, and the one engagement mail switch. Both are
/// stored on the account (`/api/v1/daily-goal`, `/api/v1/email-prefs`), so
/// the website's Instellingen shows the same values.
class DailyGoalSettingsSection extends ConsumerWidget {
  const DailyGoalSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final p = ref.watch(dailyGoalProvider).progress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 28),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 8),
          child: Eyebrow(tr('daily_goal.daily_goal_settings_section.dagdoel')),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SettingsCard(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Text(
                p.reached
                    ? tr('daily_goal.daily_goal_settings_section.vandaag-gehaald-minuten', {'minutes': p.minutes})
                    : tr('daily_goal.daily_goal_settings_section.vandaag-van-minuten-gelezen', {'minutesRead': p.minutesRead, 'minutes': p.minutes}),
                style: AppTheme.meta,
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 16),
              child: DailyGoalChoices(source: 'settings'),
            ),
            const _WinbackMailRow(),
          ]),
        ),
      ],
    );
  }
}

/// `GET/PATCH /api/v1/email-prefs` -> `{ winback, all }`.
final winbackMailPrefProvider = FutureProvider.autoDispose<bool>((ref) async {
  final ApiClient client = ref.watch(apiClientProvider);
  final res = await client.dio.get<dynamic>('/email-prefs');
  final data = (res.data as Map?) ?? const {};
  return data['winback'] != false && data['all'] != false;
});

class _WinbackMailRow extends ConsumerStatefulWidget implements SettingsRowLike {
  const _WinbackMailRow();

  @override
  ConsumerState<_WinbackMailRow> createState() => _WinbackMailRowState();
}

class _WinbackMailRowState extends ConsumerState<_WinbackMailRow> {
  bool? _value;

  Future<void> _set(bool next) async {
    final before = _value;
    setState(() => _value = next);
    try {
      await ref.read(apiClientProvider).dio.patch<dynamic>('/email-prefs', data: {'winback': next});
    } catch (_) {
      if (!mounted) return;
      setState(() => _value = before);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr('daily_goal.daily_goal_settings_section.opslaan-is-niet-gelukt-probeer-het')),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return const SizedBox.shrink();
    final loaded = ref.watch(winbackMailPrefProvider);
    final value = _value ?? loaded.value;
    return SettingsRow(
      label: tr('daily_goal.daily_goal_settings_section.mail-als-ik-een-tijdje-weg'),
      subtitle: tr('daily_goal.daily_goal_settings_section.na-3-7-en-14-dagen'),
      switchValue: value ?? true,
      onSwitchChanged: value == null ? null : _set,
    );
  }
}
