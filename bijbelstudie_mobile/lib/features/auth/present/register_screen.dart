import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../onboarding/data/onboarding_gate.dart';
import 'auth_controller.dart';
import 'widgets/auth_providers.dart';
import 'widgets/auth_ui.dart';
import 'widgets/user_data_info_link.dart';
import '../../../i18n/i18n.dart';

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
    void back() => Navigator.of(context).maybePop();

    return AuthPage(
      title: tr('auth.register_screen.account-aanmaken'),
      sub:
          tr('auth.register_screen.maak-een-account-aan-om-je'),
      onBack: back,
      footer: [
        AuthSwitch(
          question: tr('auth.register_screen.heb-je-al-een-account'),
          action: tr('auth.register_screen.inloggen'),
          onTap: widget.onLogin ?? back,
        ),
        buildUserDataInfoLink(context),
      ],
      children: [
        AuthField(
          label: tr('auth.register_screen.naam'),
          hint: tr('auth.register_screen.je-naam'),
          controller: _nameController,
          autofill: AutofillHints.name,
        ),
        const SizedBox(height: 14),
        AuthField(
          label: tr('auth.register_screen.e-mail'),
          hint: tr('auth.register_screen.jij-voorbeeld-nl'),
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          autofill: AutofillHints.email,
        ),
        const SizedBox(height: 14),
        AuthField(
          label: tr('auth.register_screen.wachtwoord'),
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
          label: tr('auth.register_screen.registreren'),
          size: AppButtonSize.large,
          loading: isLoading,
          onPressed: isLoading ? null : _register,
        ),
        AuthProviders(
          onGoogle: isLoading ? null : _registerWithGoogle,
          onApple: isLoading ? null : _registerWithApple,
        ),
      ],
    );
  }
}
