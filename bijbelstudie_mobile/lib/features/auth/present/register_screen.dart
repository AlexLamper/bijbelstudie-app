import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/google_sign_in_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../onboarding/data/onboarding_gate.dart';
import 'auth_controller.dart';
import 'widgets/apple_sign_in_button.dart' show isAppleSignInAvailable;
import 'widgets/auth_ui.dart';
import 'widgets/google_logo_icon.dart';
import 'widgets/google_sign_in_button.dart';
import 'widgets/user_data_info_link.dart';

/// "Account aanmaken": name, e-mail and password, or Google or Apple. A whole
/// screen, opened from Inloggen (and at `/register`).
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.onLogin});

  /// "Inloggen" under the form; goes back when not given.
  final VoidCallback? onLogin;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _error;

  /// Whether the in-flight auth call is the plain register form rather than
  /// Google or Apple - those can just as well sign an *existing* account back
  /// in, so only this form is a guaranteed-new account that can skip straight
  /// to the setup wizard without asking the server first.
  bool _isRegisterAction = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    _isRegisterAction = true;
    setState(() => _error = null);
    await ref.read(authControllerProvider.notifier).register(
      _nameController.text,
      _emailController.text,
      _passwordController.text,
    );
  }

  Future<void> _registerWithGoogle() async {
    _isRegisterAction = false;
    setState(() => _error = null);
    await ref.read(authControllerProvider.notifier).signInWithGoogle();
  }

  Future<void> _registerWithApple() async {
    // Same reasoning as Google: the server decides where they land.
    _isRegisterAction = false;
    setState(() => _error = null);
    await ref.read(authControllerProvider.notifier).signInWithApple();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authControllerProvider, (previous, next) {
      // Whichever auth surface is on top decides where the user goes.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;

      if (next.hasValue && next.value != null) {
        // `onError` is not optional: the user is authenticated the moment this
        // runs, and a swallowed failure would leave them stuck here.
        resolvePostAuthRoute(ref, isNewAccount: _isRegisterAction)
            .then((route) {
              if (context.mounted) context.go(route);
            })
            .catchError((_) {
              if (context.mounted) context.go('/dashboard');
            });
      } else if (next.hasError) {
        setState(
          () => _error = next.error.toString().replaceAll('Exception: ', ''),
        );
      }
    });
    AppTheme.dependOn(context);

    final isLoading = ref.watch(authControllerProvider).isLoading;
    // Guideline 4.8: Google on iOS obliges Sign in with Apple beside it.
    final showApple = isAppleSignInAvailable;
    final googleInit = GoogleSignInConfig.isAvailable
        ? ref.watch(googleSignInInitProvider)
        : const AsyncValue<void>.data(null);
    final showGoogle = GoogleSignInConfig.isAvailable && !googleInit.hasError;
    final googleBusy = isLoading || !googleInit.hasValue;

    void back() => Navigator.of(context).maybePop();

    return AuthPage(
      title: 'Account aanmaken',
      sub:
          'Maak een account aan om je leesvoortgang, notities en '
          'markeringen op te slaan en te synchroniseren met de website.',
      onBack: back,
      footer: [
        TextButton(
          onPressed: widget.onLogin ?? back,
          child: Text.rich(
            TextSpan(
              style: AppTheme.meta.copyWith(
                fontSize: 13.5,
                color: AppTheme.inkSoft,
              ),
              children: [
                const TextSpan(text: 'Heb je al een account? '),
                TextSpan(
                  text: 'Inloggen',
                  style: TextStyle(
                    color: AppTheme.tealStrong,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        buildUserDataInfoLink(context),
      ],
      children: [
        AuthField(
          label: 'Naam',
          hint: 'Je naam',
          controller: _nameController,
          autofill: AutofillHints.name,
        ),
        const SizedBox(height: 14),
        AuthField(
          label: 'E-mail',
          hint: 'jij@voorbeeld.nl',
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          autofill: AutofillHints.email,
        ),
        const SizedBox(height: 14),
        AuthField(
          label: 'Wachtwoord',
          hint: '••••••••',
          controller: _passwordController,
          password: true,
          autofill: AutofillHints.newPassword,
          action: TextInputAction.done,
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: AppTheme.meta.copyWith(color: AppTheme.danger)),
        ],
        const SizedBox(height: 18),
        AppButton(
          label: 'Registreren',
          size: AppButtonSize.large,
          loading: isLoading,
          onPressed: isLoading ? null : _register,
        ),
        if (showGoogle || showApple) ...[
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
                          isLoading: googleBusy,
                          onPressed: googleBusy ? null : _registerWithGoogle,
                        )
                      : Semantics(
                          label: 'Doorgaan met Google',
                          child: AppButton(
                            label: 'Google',
                            kind: AppButtonKind.secondary,
                            leadingWidget: const GoogleLogoIcon(size: 19),
                            onPressed: googleBusy ? null : _registerWithGoogle,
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
                    onPressed: isLoading ? null : _registerWithApple,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
