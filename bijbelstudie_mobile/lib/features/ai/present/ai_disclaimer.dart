import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';

/// Per device, not per account: what matters is that whoever is holding the
/// phone has read it once. Bump the suffix when the wording changes enough that
/// everyone should see it again.
const String kAiDisclaimerKey = 'ai_disclaimer_accepted_v1';

Future<bool>? _open;

/// True while the popup is up. The guide's card is painted over every route and
/// would cover its button, so it steps aside for as long as this is set.
final ValueNotifier<bool> aiDisclaimerShowing = ValueNotifier(false);

/// Shows the "AI kan fouten maken" popup the first time the assistant is used,
/// and resolves true once the reader has acknowledged it. It cannot be swiped
/// or tapped away; only the button closes it.
Future<bool> ensureAiDisclaimer(BuildContext context) {
  // Opening the tab and tapping a suggestion can both ask at once.
  return _open ??= _ask(context).whenComplete(() => _open = null);
}

Future<bool> _ask(BuildContext context) async {
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(kAiDisclaimerKey) ?? false) return true;
  } catch (_) {
    // Storage unavailable: show the popup rather than skip it.
  }
  if (!context.mounted) return false;

  aiDisclaimerShowing.value = true;
  final accepted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => PopScope(
      canPop: false,
      child: AlertDialog(
        icon: LucideIcon(LucideIcons.info, size: 24, color: AppTheme.teal),
        title: Text(
          'Let op: AI kan fouten maken',
          textAlign: TextAlign.center,
          style: AppTheme.h2,
        ),
        content: SingleChildScrollView(
          child: Text(
            'Gebruik de AI-assistent nooit als bron van theologische '
            'informatie. Ga daarvoor altijd naar de Bijbel zelf en toets elk '
            'antwoord daaraan.',
            textAlign: TextAlign.center,
            style: AppTheme.body,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          AppButton(
            label: 'Ik begrijp het',
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    ),
  ).whenComplete(() => aiDisclaimerShowing.value = false);
  if (accepted != true) return false;
  try {
    await prefs?.setBool(kAiDisclaimerKey, true);
  } catch (_) {}
  return true;
}
