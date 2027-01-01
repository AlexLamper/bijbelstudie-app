import 'package:flutter/widgets.dart';
import '../../../i18n/i18n.dart';

/// Every work as a book or a scroll (`art_volumes.dart`); the same map as the
/// website's (`components/bronnen/parts.tsx`). A work the app does not know yet
/// gets a plain book.
const _art = {
  'drie-algemene-belijdenissen': 'rolBelijdenissen',
  'nederlandse-geloofsbelijdenis': 'rolNgb',
  'heidelbergse-catechismus': 'boekHeidelberg',
  'dordtse-leerregels': 'boekDordt',
  'kort-begrip': 'boekKortBegrip',
  'hellenbroek': 'boekHellenbroek',
  'ledeboer': 'boekLedeboer',
  'liturgische-formulieren': 'boekFormulieren',
  'christelijke-gebeden': 'rolGebeden',
  'kerkorde-dordrecht': 'boekKerkorde',
  'ziekentroost': 'boekZiekentroost',
};

String artForWork(String slug) => _art[slug] ?? tr('bronnen.bronnen_parts.boek');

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
