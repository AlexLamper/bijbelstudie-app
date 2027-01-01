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
import 'forgot_password_screen.dart';
import 'register_screen.dart';
import 'splash_screen.dart' show BijbelStudieWordmark;
import 'widgets/apple_sign_in_button.dart' show isAppleSignInAvailable;
import 'widgets/auth_providers.dart';
import 'widgets/auth_ui.dart';
import 'widgets/google_logo_icon.dart';
import 'widgets/google_sign_in_button.dart';
import 'widgets/user_data_info_link.dart';
import '../../../i18n/i18n.dart';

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
  /// True while the email login screen is open. It is its own route, so
  /// without this the listener below would think another screen is on top
  /// (see the register note) and never navigate after an email login.
  bool _emailOpen = false;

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
    setState(() => _emailOpen = true);
    final toRegister = await openAuthPage<bool>(
      context,
      _EmailLoginScreen(sessionExpired: _expired),
    );
    if (!mounted) return;
    setState(() => _emailOpen = false);
    if (toRegister == true) await _openRegister();
  }

  /// That screen navigates on its own, so [_emailOpen] stays false here: two
  /// listeners would race between the setup wizard and the dashboard.
  Future<void> _openRegister() async {
    final toLogin = await openAuthPage<bool>(
      context,
      Builder(
        builder: (page) => RegisterScreen(
          onLogin: () => Navigator.of(page).pop(true),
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
      // Registering is *pushed* on top of this screen, so this State stays
      // mounted and keeps listening while the user registers. Only the screen
      // actually on top may act - or this one, while its own email login is open.
      final onTop = ModalRoute.of(context)?.isCurrent ?? true;
      if (!onTop && !_emailOpen) return;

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
      } else if (next.hasError && !_emailOpen) {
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
                final art = (constraints.maxHeight - 500).clamp(120.0, 216.0);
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
                              child: LivingDrawing('christenreis', size: art),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                            child: Column(
                              children: [
                                Text(
                                  tr('auth.login_screen.begrijp-wat-je-leest'),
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
                                    tr('auth.login_screen.elke-dag-een-korte-les-bij'),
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
                                    label: tr('auth.login_screen.doorgaan-met-apple'),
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
                                      label: tr('auth.login_screen.doorgaan-met-google'),
                                      kind: AppButtonKind.secondary,
                                      size: AppButtonSize.large,
                                      leadingWidget: const GoogleLogoIcon(size: 19),
                                      onPressed: googleBusy ? null : _loginWithGoogle,
                                    ),
                                  const SizedBox(height: 12),
                                ],
                                AppButton(
                                  label: tr('auth.login_screen.doorgaan-met-e-mail'),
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
                                      TextSpan(
                                        text: tr('auth.login_screen.door-verder-te-gaan-ga-je'),
                                      ),
                                      link(tr('auth.login_screen.voorwaarden'), AppConfig.termsOfServiceUrl),
                                      TextSpan(text: tr('auth.login_screen.en-het')),
                                      link(tr('auth.login_screen.privacybeleid'), AppConfig.privacyPolicyUrl),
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
                                        TextSpan(text: tr('auth.login_screen.heb-je-al-een-account')),
                                        TextSpan(
                                          text: tr('auth.login_screen.log-dan-in'),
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
                tr('auth.login_screen.je-sessie-is-verlopen-log-opnieuw'),
                style: AppTheme.meta.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: tr('auth.login_screen.melding-sluiten'),
              onPressed: onClose,
              icon: const LucideIcon(LucideIcons.x, size: 18, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

/// Email + password for people who already have an account. The screen under
/// it does the navigating (see `_emailOpen`).
class _EmailLoginScreen extends ConsumerStatefulWidget {
  const _EmailLoginScreen({this.sessionExpired = false});

  final bool sessionExpired;

  @override
  ConsumerState<_EmailLoginScreen> createState() => _EmailLoginScreenState();
}

class _EmailLoginScreenState extends ConsumerState<_EmailLoginScreen> {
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

  Future<void> _provider(Future<void> Function(AuthController) signIn) {
    setState(() => _error = null);
    return signIn(ref.read(authControllerProvider.notifier));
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
    return AuthPage(
      title: tr('auth.login_screen.inloggen'),
      sub: widget.sessionExpired
          ? tr('auth.login_screen.je-sessie-is-verlopen-log-opnieuw')
          : tr('auth.login_screen.welkom-terug-ga-verder-waar-je'),
      onBack: () => Navigator.of(context).maybePop(),
      footer: [
        AuthSwitch(
          question: tr('auth.login_screen.nog-geen-account'),
          action: tr('auth.login_screen.registreren'),
          onTap: () => Navigator.of(context).pop(true),
        ),
        buildUserDataInfoLink(context),
      ],
      children: [
        const Center(child: LivingDrawing('house', size: 84)),
        const SizedBox(height: 8),
        AuthField(
          label: tr('auth.login_screen.e-mail'),
          hint: tr('auth.login_screen.jij-voorbeeld-nl'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofill: AutofillHints.email,
        ),
        const SizedBox(height: 14),
        AuthField(
          label: tr('auth.login_screen.wachtwoord'),
          hint: '••••••••',
          controller: _password,
          password: true,
          autofill: AutofillHints.password,
          action: TextInputAction.done,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            style: TextButton.styleFrom(padding: const EdgeInsets.only(left: 12)),
            onPressed: isLoading
                ? null
                : () => openAuthPage<void>(
                    context,
                    ForgotPasswordScreen(email: _email.text.trim()),
                  ),
            child: Text(
              tr('auth.login_screen.wachtwoord-vergeten'),
              style: AppTheme.meta.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.tealStrong,
              ),
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 2),
          Text(_error!, style: AppTheme.meta.copyWith(color: AppTheme.danger)),
        ],
        SizedBox(height: _error == null ? 4 : 14),
        AppButton(
          label: tr('auth.login_screen.inloggen'),
          size: AppButtonSize.large,
          loading: isLoading,
          onPressed: isLoading ? null : _login,
        ),
        AuthProviders(
          onGoogle: isLoading ? null : () => _provider((c) => c.signInWithGoogle()),
          onApple: isLoading ? null : () => _provider((c) => c.signInWithApple()),
        ),
      ],
    );
  }
}
