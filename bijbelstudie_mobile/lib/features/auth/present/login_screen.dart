import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/google_sign_in_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/custom_text_field.dart';
import '../../../core/ui/pressable.dart';
import '../../../core/ui/primary_button.dart';
import '../../onboarding/data/onboarding_gate.dart';
import '../../onboarding/present/onboarding_ui.dart';
import 'auth_controller.dart';
import 'widgets/apple_sign_in_button.dart' show isAppleSignInAvailable;
import 'widgets/google_logo_icon.dart';
import 'widgets/google_sign_in_button.dart';

/// Sign-in / sign-up, redesigned in Dec 2026: a short nature photo with the
/// logo, the promise "Stop met Bijbellezen zonder het te begrijpen", and the
/// three ways in at the bottom. Apple and Google create an account or log in;
/// "Doorgaan met e-mail" creates one; "Log dan in" opens email + password.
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

  @override
  void initState() {
    super.initState();
    if (widget.sessionExpired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Je sessie is verlopen. Log opnieuw in.')),
        );
        _openEmailLogin();
      });
    }
  }

  Future<void> _loginWithGoogle() =>
      ref.read(authControllerProvider.notifier).signInWithGoogle();

  Future<void> _loginWithApple() =>
      ref.read(authControllerProvider.notifier).signInWithApple();

  Future<void> _openEmailLogin() async {
    setState(() => _sheetOpen = true);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.paperRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _EmailLoginSheet(),
    );
    if (mounted) setState(() => _sheetOpen = false);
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
      } else if (next.hasError) {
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

    final mutedStyle = TextStyle(
      fontFamily: AppTheme.sansFontName,
      fontSize: 12,
      height: 1.5,
      color: AppTheme.inkMuted,
    );
    final linkStyle = mutedStyle.copyWith(
      color: AppTheme.inkSoft,
      decoration: TextDecoration.underline,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.paperRaised,
        body: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PhotoHeader(topInset: MediaQuery.paddingOf(context).top),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 30, 24, 0),
                      child: Column(
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(text: 'Stop met Bijbellezen zonder het te '),
                                TextSpan(
                                  text: 'begrijpen',
                                  style: TextStyle(color: AppTheme.logoGreen),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: AppTheme.displayFontName,
                              fontSize: 29,
                              height: 1.18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.6,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              'Maak een gratis account of log in. Het duurt maar een paar seconden.',
                              textAlign: TextAlign.center,
                              style: onboardingSub,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Pushes the buttons to the bottom of the screen, with at
                    // least 40px under the subtitle on short phones.
                    const Expanded(child: SizedBox(height: 40)),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        24,
                        0,
                        24,
                        MediaQuery.paddingOf(context).bottom + 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isAppleSignInAvailable) ...[
                            _AuthButton(
                              label: 'Doorgaan met Apple',
                              icon: const Icon(Icons.apple, size: 22, color: Colors.white),
                              dark: true,
                              onPressed: isLoading ? null : _loginWithApple,
                            ),
                            const SizedBox(height: 10),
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
                              _AuthButton(
                                label: 'Doorgaan met Google',
                                icon: const GoogleLogoIcon(size: 20),
                                onPressed: googleBusy ? null : _loginWithGoogle,
                              ),
                            const SizedBox(height: 10),
                          ],
                          _AuthButton(
                            label: 'Doorgaan met e-mail',
                            icon: Icon(Icons.mail_outline_rounded, size: 21, color: AppTheme.inkSoft),
                            onPressed: isLoading ? null : () => context.push('/register'),
                          ),
                          const SizedBox(height: 18),
                          Text.rich(
                            TextSpan(
                              style: mutedStyle,
                              children: [
                                const TextSpan(text: 'Door verder te gaan ga je akkoord met de '),
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.baseline,
                                  baseline: TextBaseline.alphabetic,
                                  child: GestureDetector(
                                    onTap: () => _open(AppConfig.termsOfServiceUrl),
                                    child: Text('voorwaarden', style: linkStyle),
                                  ),
                                ),
                                const TextSpan(text: ' en het '),
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.baseline,
                                  baseline: TextBaseline.alphabetic,
                                  child: GestureDetector(
                                    onTap: () => _open(AppConfig.privacyPolicyUrl),
                                    child: Text('privacybeleid', style: linkStyle),
                                  ),
                                ),
                                const TextSpan(text: '.'),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 14),
                          Center(
                            child: TextButton(
                              onPressed: isLoading ? null : _openEmailLogin,
                              child: Text.rich(
                                TextSpan(
                                  style: TextStyle(
                                    fontFamily: AppTheme.sansFontName,
                                    fontSize: 15,
                                    color: AppTheme.inkSoft,
                                  ),
                                  children: [
                                    const TextSpan(text: 'Heb je al een account? '),
                                    TextSpan(
                                      text: 'Log dan in',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.logoGreen,
                                      ),
                                    ),
                                  ],
                                ),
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
          ),
        ),
      ),
    );
  }
}

class _PhotoHeader extends StatelessWidget {
  const _PhotoHeader({required this.topInset});

  final double topInset;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 230,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/daytext/215.jpg',
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.1),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.6, 1],
                colors: [Color(0x4D000000), Color(0x0D000000), Color(0x1A000000)],
              ),
            ),
          ),
          Positioned(left: 24, top: topInset + 16, child: const LogoChip()),
        ],
      ),
    );
  }
}

class _AuthButton extends StatelessWidget {
  const _AuthButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.dark = false,
  });

  final String label;
  final Widget icon;
  final VoidCallback? onPressed;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Material(
        color: dark ? Colors.black : AppTheme.paperRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: dark ? BorderSide.none : BorderSide(color: AppTheme.rule),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: AppHaptics.tap(onPressed),
          child: SizedBox(
            height: 54,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                const SizedBox(width: 10),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppTheme.sansFontName,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: dark ? Colors.white : AppTheme.ink,
                  ),
                ),
              ],
            ),
          ),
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
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() =>
      ref.read(authControllerProvider.notifier).login(_email.text, _password.text);

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authControllerProvider).isLoading;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Inloggen', style: onboardingHeading()),
          const SizedBox(height: 20),
          CustomTextField(
            label: 'E-mail',
            hintText: 'jij@voorbeeld.nl',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 16),
          CustomTextField(
            label: 'Wachtwoord',
            hintText: '••••••••',
            controller: _password,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            suffixIcon: IconButton(
              icon: Icon(
                _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                size: 20,
                color: AppTheme.inkMuted,
              ),
              tooltip: _obscure ? 'Wachtwoord tonen' : 'Wachtwoord verbergen',
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            text: 'Inloggen',
            isLoading: isLoading,
            onPressed: isLoading ? null : _login,
          ),
        ],
      ),
    );
  }
}
