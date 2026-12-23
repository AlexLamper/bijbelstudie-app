import 'package:flutter/widgets.dart';

/// The living drawing of each work; the same map as the website's
/// (`components/bronnen/parts.tsx`). A work the app does not know yet gets the
/// open book.
const _art = {
  'drie-algemene-belijdenissen': 'bronBelijdenissen',
  'nederlandse-geloofsbelijdenis': 'bronNgb',
  'heidelbergse-catechismus': 'bronHeidelberg',
  'dordtse-leerregels': 'bronDordt',
  'kort-begrip': 'bronKortBegrip',
  'hellenbroek': 'bronHellenbroek',
  'ledeboer': 'bronLedeboer',
  'liturgische-formulieren': 'bronFormulieren',
  'christelijke-gebeden': 'bronGebeden',
  'kerkorde-dordrecht': 'bronKerkorde',
  'ziekentroost': 'bronZiekentroost',
};

String artForWork(String slug) => _art[slug] ?? 'bookOpen';

/// `.a-rise`: fades in while it comes up ten points.
class BronRise extends StatelessWidget {
  const BronRise({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: const Cubic(.2, .8, .3, 1),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(offset: Offset(0, 10 * (1 - t)), child: child),
      ),
    );
  }
}
