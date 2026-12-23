import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/google_sign_in_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../onboarding/data/onboarding_gate.dart';
import '../../onboarding/present/onboarding_ui.dart';
import 'auth_controller.dart';
import 'register_screen.dart';
import 'splash_screen.dart' show BijbelStudieWordmark;
import 'widgets/apple_sign_in_button.dart' show isAppleSignInAvailable;
import 'widgets/auth_ui.dart';
import 'widgets/google_logo_icon.dart';
import 'widgets/google_sign_in_button.dart';

/// Where a signed-out reader starts: the logo, a living drawing and the ways
/// in. Apple and Google create an account or log in; "Doorgaan met e-mail"
/// opens "Account aanmaken"; "Log dan in" opens e-mail and password.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.sessionExpired = false});

  /// Set when the router lands here after [ApiClient.onSessionExpired] fired,
  /// so the reader is told why they are suddenly looking at the login screen.
  final bool sessionExpired;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  /// True while the email login sheet is open. The sheet is its own route, so
  /// without this the listener below would think another screen is on top
  /// (see the `/register` note) and never navigate after a sheet login.
  bool _sheetOpen = false;

  /// "Je sessie is verlopen", until it is closed.
  late bool _expired = widget.sessionExpired;

  @override
  void initState() {
    super.initState();
    if (widget.sessionExpired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openEmailLogin();
      });
    }
  }

  Future<void> _loginWithGoogle() =>
      ref.read(authControllerProvider.notifier).signInWithGoogle();

  Future<void> _loginWithApple() =>
      ref.read(authControllerProvider.notifier).signInWithApple();

  Future<void> _openEmailLogin() async {
    setState(() => _sheetOpen = true);
    await showAuthSheet<void>(context, const _EmailLoginSheet());
    if (mounted) setState(() => _sheetOpen = false);
  }

  /// The sheet navigates on its own, so [_sheetOpen] stays false here: two
  /// listeners would race between the setup wizard and the dashboard.
  Future<void> _openRegister() async {
    final toLogin = await showAuthSheet<bool>(
      context,
      Builder(
        builder: (sheet) => RegisterForm(
          inSheet: true,
          onClose: () => Navigator.of(sheet).pop(),
          onLogin: () => Navigator.of(sheet).pop(true),
        ),
      ),
    );
    if (toLogin == true && mounted) await _openEmailLogin();
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authControllerProvider, (previous, next) {
      // `/register` is *pushed* on top of this screen, so this State stays
      // mounted and keeps listening while the user registers. Only the screen
      // actually on top may act - or this one, while its own sheet is open.
      final onTop = ModalRoute.of(context)?.isCurrent ?? true;
      if (!onTop && !_sheetOpen) return;

      if (next.hasValue && next.value != null) {
        // `onError` is not optional: the user is authenticated the moment this
        // runs, and a swallowed failure would leave them stuck here.
        resolvePostAuthRoute(ref)
            .then((route) {
              if (context.mounted) context.go(route);
            })
            .catchError((_) {
              if (context.mounted) context.go('/dashboard');
            });
      } else if (next.hasError && !_sheetOpen) {
        final msg = next.error.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg.replaceAll('Exception: ', ''))),
        );
      }
    });

    final isLoading = ref.watch(authControllerProvider).isLoading;
    final googleInit = GoogleSignInConfig.isAvailable
        ? ref.watch(googleSignInInitProvider)
        : const AsyncValue<void>.data(null);
    final showGoogle = GoogleSignInConfig.isAvailable && !googleInit.hasError;
    final googleBusy = isLoading || !googleInit.hasValue;

    AppTheme.dependOn(context);
    final mutedStyle = AppTheme.small.copyWith(color: AppTheme.inkMuted);
    final linkStyle = mutedStyle.copyWith(
      color: AppTheme.inkSoft,
      decoration: TextDecoration.underline,
      decorationColor: AppTheme.inkSoft,
    );
    InlineSpan link(String text, String url) => WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: GestureDetector(
        onTap: () => _open(url),
        child: Text(text, style: linkStyle),
      ),
    );

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        child: Stack(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                // The drawing gives way on a short phone, the buttons do not.
                final art = (constraints.maxHeight - 500).clamp(120.0, 272.0);
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 22),
                            child: _Logo(),
                          ),
                          Expanded(
                            child: Center(
                              child: LivingDrawing('welkomPad', size: art),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                            child: Column(
                              children: [
                                Text(
                                  'Begrijp wat je leest',
                                  textAlign: TextAlign.center,
                                  style: AppTheme.h1.copyWith(
                                    fontSize: 28,
                                    height: 1.2,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 290),
                                  child: Text(
                                    'Elke dag een korte les bij de Bijbel, stap voor stap.',
                                    textAlign: TextAlign.center,
                                    style: AppTheme.body.copyWith(
                                      fontSize: 16,
                                      color: AppTheme.inkMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (isAppleSignInAvailable) ...[
                                  AppleButton(
                                    label: 'Doorgaan met Apple',
                                    onPressed: isLoading ? null : _loginWithApple,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if (showGoogle) ...[
                                  // The web build has to use Google's own button.
                                  if (kIsWeb)
                                    buildGoogleSignInButton(
                                      context: context,
                                      isLoading: googleBusy,
                                      onPressed: googleBusy ? null : _loginWithGoogle,
                                    )
                                  else
                                    AppButton(
                                      label: 'Doorgaan met Google',
                                      kind: AppButtonKind.secondary,
                                      size: AppButtonSize.large,
                                      leadingWidget: const GoogleLogoIcon(size: 19),
                                      onPressed: googleBusy ? null : _loginWithGoogle,
                                    ),
                                  const SizedBox(height: 12),
                                ],
                                AppButton(
                                  label: 'Doorgaan met e-mail',
                                  kind: AppButtonKind.secondary,
                                  size: AppButtonSize.large,
                                  leadingWidget: LucideIcon(
                                    LucideIcons.mail,
                                    size: 20,
                                    color: AppTheme.ink,
                                  ),
                                  onPressed: isLoading ? null : _openRegister,
                                ),
                                const SizedBox(height: 18),
                                Text.rich(
                                  TextSpan(
                                    style: mutedStyle,
                                    children: [
                                      const TextSpan(
                                        text: 'Door verder te gaan ga je akkoord met de ',
                                      ),
                                      link('voorwaarden', AppConfig.termsOfServiceUrl),
                                      const TextSpan(text: ' en het '),
                                      link('privacybeleid', AppConfig.privacyPolicyUrl),
                                      const TextSpan(text: '.'),
                                    ],
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                TextButton(
                                  onPressed: isLoading ? null : _openEmailLogin,
                                  child: Text.rich(
                                    TextSpan(
                                      style: AppTheme.body.copyWith(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                        color: AppTheme.inkSoft,
                                      ),
                                      children: [
                                        const TextSpan(text: 'Heb je al een account? '),
                                        TextSpan(
                                          text: 'Log dan in',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.tealStrong,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            if (_expired)
              Positioned(
                left: 16,
                right: 16,
                top: 14,
                child: _ExpiredNotice(
                  onClose: () => setState(() => _expired = false),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.asset('assets/images/app_icon.png', width: 30, height: 30),
        ),
        const SizedBox(width: 9),
        const BijbelStudieWordmark(fontSize: 18),
      ],
    );
  }
}

class _ExpiredNotice extends StatelessWidget {
  const _ExpiredNotice({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1F2937),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Je sessie is verlopen. Log opnieuw in.',
                style: AppTheme.meta.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Melding sluiten',
              onPressed: onClose,
              icon: const LucideIcon(LucideIcons.x, size: 18, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

/// Email + password for people who already have an account.
class _EmailLoginSheet extends ConsumerStatefulWidget {
  const _EmailLoginSheet();

  @override
  ConsumerState<_EmailLoginSheet> createState() => _EmailLoginSheetState();
}

class _EmailLoginSheetState extends ConsumerState<_EmailLoginSheet> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() {
    setState(() => _error = null);
    return ref
        .read(authControllerProvider.notifier)
        .login(_email.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authControllerProvider, (_, next) {
      if (next.hasError && !next.isLoading) {
        setState(() => _error = next.error.toString().replaceAll('Exception: ', ''));
      }
    });
    AppTheme.dependOn(context);
    final isLoading = ref.watch(authControllerProvider).isLoading;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Inloggen', style: AppTheme.h1)),
            const SheetClose(),
          ],
        ),
        const SizedBox(height: 14),
        AuthField(
          label: 'E-mail',
          hint: 'jij@voorbeeld.nl',
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofill: AutofillHints.email,
        ),
        const SizedBox(height: 14),
        AuthField(
          label: 'Wachtwoord',
          hint: '••••••••',
          controller: _password,
          password: true,
          autofill: AutofillHints.password,
          action: TextInputAction.done,
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: AppTheme.meta.copyWith(color: AppTheme.danger)),
        ],
        const SizedBox(height: 20),
        AppButton(
          label: 'Inloggen',
          size: AppButtonSize.large,
          loading: isLoading,
          onPressed: isLoading ? null : _login,
        ),
      ],
    );
  }
}
