import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_button.dart';
import '../../../../core/ui/lucide_icon.dart';

Future<void> _open(String url) async {
  final uri = Uri.tryParse(url);
  if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Data-handling disclosure shown under the login and register forms.
///
/// The plain-language summary is the part a user actually reads, but a summary
/// is not a policy: app review expects the real, hosted documents to be
/// reachable from the screen that collects the account details. So the dialog
/// links out to both rather than paraphrasing them and stopping there.
Widget buildUserDataInfoLink(BuildContext context) {
  final theme = Theme.of(context);

  return Opacity(
    opacity: 0.72,
    child: TextButton(
      onPressed: () => showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Hoe we met je gegevens omgaan', style: AppTheme.h2),
                const SizedBox(height: 10),
                Text(
                  'Bij het inloggen of registreren gebruiken we alleen gegevens die '
                  'nodig zijn om je account te laten werken, zoals je naam, e-mailadres '
                  'en inloggegevens.\n\n'
                  'Je gegevens worden via beveiligde verbindingen verzonden en we delen '
                  'ze niet voor advertenties zonder jouw toestemming.\n\n'
                  'Je kunt je account op elk moment zelf verwijderen in de app, via '
                  'Profiel → Account verwijderen. Dat verwijdert je account en je '
                  'gegevens volgens ons privacybeleid. Lukt het niet, dan kun je ons '
                  'bereiken via info@bijbelstudie.io.',
                  style: AppTheme.body,
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: AppTheme.rule),
                _LegalLink(
                  label: 'Lees het privacybeleid',
                  url: AppConfig.privacyPolicyUrl,
                ),
                Divider(height: 1, color: AppTheme.rule),
                _LegalLink(
                  label: 'Lees de algemene voorwaarden',
                  url: AppConfig.termsOfServiceUrl,
                ),
                const SizedBox(height: 8),
                AppButton(
                  label: 'Sluiten',
                  kind: AppButtonKind.secondary,
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        minimumSize: const Size(0, 0),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        'Meer over gegevensgebruik',
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 12,
          color: AppTheme.inkMuted,
          decoration: TextDecoration.underline,
          decorationColor: AppTheme.ruleStrong,
        ),
      ),
    ),
  );
}

class _LegalLink extends StatelessWidget {
  const _LegalLink({required this.label, required this.url});

  final String label;
  final String url;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return InkWell(
      onTap: () => _open(url),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppTheme.link)),
            LucideIcon(LucideIcons.externalLink, size: 17, color: AppTheme.tealStrong),
          ],
        ),
      ),
    );
  }
}
