import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../dashboard/present/streak_popup.dart';
import 'tour_controller.dart';

/// `/tour` - the entry point to the onboarding guide.
///
/// This used to *be* the walkthrough: six full-screen pages, each an icon and
/// a paragraph. Then it was a spotlight tour over the real app. Now it starts
/// the hands-on guide (`tour_controller.dart`), which has the reader mark a
/// verse, swipe to Studie, ask the assistant and open the commentary on the
/// Bijbel tab itself, and then study one chapter on the Studie tab - so this route's whole job is to turn it on and get out
/// of the way ([TourHost] paints the guide above every route).
///
/// The route is kept rather than removed because its call sites depend on it:
/// [resolvePostAuthRoute] and the end of setup send a fresh account here, and
/// Profiel's "Rondleiding opnieuw bekijken" pushes it.
class TourScreen extends ConsumerStatefulWidget {
  const TourScreen({super.key});

  @override
  ConsumerState<TourScreen> createState() => _TourScreenState();
}

class _TourScreenState extends ConsumerState<TourScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_launch()));
  }

  /// True while the streak popup is up, so no loader spins behind it.
  bool _popup = false;

  Future<void> _launch() async {
    if (!mounted) return;

    // Reached by push (a replay from Profiel) or by go (straight after setup,
    // with no back stack). Either way the guide happens on the Bijbel tab, and
    // `go` replaces the whole stack, this route included: popping back to it
    // would land on a blank launcher.
    final replay = context.canPop();

    // A new account sees its streak first ("Je leesreeks"), and the guide
    // starts once that is closed - the guide runs on the Bijbel tab and Start
    // stands back while it does, so this is the popup's only chance on day
    // one. Once a day, shared with Start (`streak_popup.dart`).
    if (!replay) {
      setState(() => _popup = true);
      try {
        await showStreakPopupBeforeTour(context, ref);
      } catch (_) {
        // The popup is a nicety; it must never keep the guide from starting.
      }
      if (!mounted) return;
    }

    startGuidedTour(ref, replay: replay);
    context.go('/study');
  }

  @override
  Widget build(BuildContext context) {
    // Never seen for more than a frame (or behind the streak popup). It exists
    // so the route has something to build, and it is on brand rather than
    // blank in case a slow frame makes it visible.
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: _popup ? const SizedBox.expand() : Center(child: AppLoader()),
    );
  }
}

/// Starts the guide without going through the `/tour` route.
///
/// Kept next to the route so both ways in agree about what "start the guide"
/// means. The guide puts the app on its first step's screen itself.
void startGuidedTour(WidgetRef ref, {bool replay = false}) {
  ref.read(tourControllerProvider.notifier).start(replay: replay);
}
