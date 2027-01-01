import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../onboarding/present/onboarding_ui.dart';
import 'auth_controller.dart';
import 'widgets/auth_ui.dart';
import '../../../i18n/i18n.dart';

/// "Wachtwoord vergeten": mails a link; the new password is chosen on the site.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.email = ''});

  /// What was already typed on Inloggen.
  final String email;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.email);
  bool _busy = false;
  String? _error;
  String? _sent;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = tr('auth.forgot_password_screen.voer-een-geldig-e-mailadres-in'));
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await ref
          .read(authRepositoryProvider)
          .requestPasswordReset(email);
      if (mounted) setState(() => _sent = message);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    void back() => Navigator.of(context).maybePop();
    final sent = _sent;
    return AuthPage(
      title: sent == null ? tr('auth.forgot_password_screen.wachtwoord-vergeten') : tr('auth.forgot_password_screen.kijk-in-je-mail'),
      sub: sent ??
          tr('auth.forgot_password_screen.vul-je-e-mailadres-in-we'),
      onBack: back,
      children: [
        const Center(child: LivingDrawing('letter', size: 128)),
        const SizedBox(height: 18),
        if (sent == null) ...[
          AuthField(
            label: tr('auth.forgot_password_screen.e-mail'),
            hint: tr('auth.forgot_password_screen.jij-voorbeeld-nl'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofill: AutofillHints.email,
            action: TextInputAction.done,
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: AppTheme.meta.copyWith(color: AppTheme.danger)),
          ],
          const SizedBox(height: 20),
        ],
        AppButton(
          label: sent == null ? tr('auth.forgot_password_screen.stuur-de-link') : tr('auth.forgot_password_screen.terug-naar-inloggen'),
          size: AppButtonSize.large,
          loading: _busy,
          onPressed: _busy
              ? null
              : sent == null
              ? _send
              : back,
        ),
      ],
    );
  }
}
