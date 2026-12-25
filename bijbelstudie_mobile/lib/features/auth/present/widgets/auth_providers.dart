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

/// "Of ga verder met" Google or Apple, under both e-mail forms. The server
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
                'OF GA VERDER MET',
                style: AppTheme.eyebrow.copyWith(color: AppTheme.inkMuted),
              ),
            ),
            Expanded(child: Divider(height: 1, color: AppTheme.rule)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (showGoogle)
              Expanded(
                // The web build has to use Google's own button.
                child: kIsWeb
                    ? buildGoogleSignInButton(
                        context: context,
                        isLoading: google == null,
                        onPressed: google,
                      )
                    : Semantics(
                        label: 'Doorgaan met Google',
                        child: AppButton(
                          label: 'Google',
                          kind: AppButtonKind.secondary,
                          leadingWidget: const GoogleLogoIcon(size: 19),
                          onPressed: google,
                        ),
                      ),
              ),
            if (showGoogle && showApple) const SizedBox(width: 10),
            if (showApple)
              Expanded(
                child: AppleButton(
                  label: 'Apple',
                  semanticLabel: 'Doorgaan met Apple',
                  height: 44,
                  onPressed: onApple,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
