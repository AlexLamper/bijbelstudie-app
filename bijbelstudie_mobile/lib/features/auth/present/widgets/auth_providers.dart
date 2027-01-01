import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/google_sign_in_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_button.dart';
import '../auth_controller.dart';
import 'apple_sign_in_button.dart' show isAppleSignInAvailable;
import 'auth_ui.dart';
import 'google_logo_icon.dart';
import 'google_sign_in_button.dart';
import '../../../../i18n/i18n.dart';

/// "Of" Apple or Google, under both e-mail forms. The server
/// finds or creates the account, so logging in and registering are one call.
class AuthProviders extends ConsumerWidget {
  const AuthProviders({super.key, required this.onGoogle, required this.onApple});

  final VoidCallback? onGoogle;
  final VoidCallback? onApple;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    // Guideline 4.8: Google on iOS obliges Sign in with Apple beside it.
    final showApple = isAppleSignInAvailable;
    final googleInit = GoogleSignInConfig.isAvailable
        ? ref.watch(googleSignInInitProvider)
        : const AsyncValue<void>.data(null);
    final showGoogle = GoogleSignInConfig.isAvailable && !googleInit.hasError;
    if (!showGoogle && !showApple) return const SizedBox.shrink();
    final google = googleInit.hasValue ? onGoogle : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: Divider(height: 1, color: AppTheme.rule)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                tr('auth.widgets.auth_providers.of'),
                style: AppTheme.eyebrow.copyWith(color: AppTheme.inkMuted),
              ),
            ),
            Expanded(child: Divider(height: 1, color: AppTheme.rule)),
          ],
        ),
        const SizedBox(height: 12),
        // Under each other at full width, in the order of the welcome screen.
        if (showApple)
          AppleButton(label: tr('auth.widgets.auth_providers.doorgaan-met-apple'), onPressed: onApple),
        if (showGoogle && showApple) const SizedBox(height: 12),
        if (showGoogle)
          // The web build has to use Google's own button.
          if (kIsWeb)
            buildGoogleSignInButton(
              context: context,
              isLoading: google == null,
              onPressed: google,
            )
          else
            AppButton(
              label: tr('auth.widgets.auth_providers.doorgaan-met-google'),
              kind: AppButtonKind.secondary,
              size: AppButtonSize.large,
              leadingWidget: const GoogleLogoIcon(size: 19),
              onPressed: google,
            ),
      ],
    );
  }
}
