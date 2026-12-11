import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../onboarding/present/onboarding_ui.dart';
import '../data/verse_widget_sync.dart';

/// The home-screen widget as Flutter draws it: the daily verse card's look
/// (`daily_verse_card.dart`) - the day's photo, a flat dark layer plus a
/// gradient, "TEKST VAN DE DAG" small on top, the reference bold and the
/// verse in Lora. The native widgets (iOS WidgetKit, Android AppWidget) copy
/// these numbers.
class VerseWidgetCard extends StatelessWidget {
  const VerseWidgetCard({
    super.key,
    required this.photoAsset,
    required this.reference,
    required this.text,
    this.small = false,
    this.radius = 22,
  });

  final String photoAsset;
  final String reference;
  final String text;
  final bool small;
  final double radius;

  @override
  Widget build(BuildContext context) {
    const shadow = [Shadow(color: Color(0x66000000), blurRadius: 4, offset: Offset(0, 1))];
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(photoAsset, fit: BoxFit.cover),
          const ColoredBox(color: Color(0x52000000)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.45, 1],
                colors: [Color(0x80000000), Color(0x47000000), Color(0x8F000000)],
              ),
            ),
          ),
          Padding(
            padding: small
                ? const EdgeInsets.fromLTRB(14, 14, 14, 12)
                : const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TEKST VAN DE DAG',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    color: Color(0xB8FFFFFF),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  reference,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: small ? 12 : 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    shadows: shadow,
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      text,
                      maxLines: small ? 4 : 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTheme.serifFontName,
                        fontSize: small ? 14 : 16,
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                        shadows: shadow,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A realistic iPhone home screen with the medium widget on top, for the
/// onboarding's widget step. Cut off at the bottom with a fade into the page.
class WidgetPhonePreview extends StatelessWidget {
  const WidgetPhonePreview({super.key});

  static const _apps = [
    ('Agenda', Icons.calendar_today_rounded, [Color(0xFFFFFFFF), Color(0xFFFFFFFF)], Color(0xFFE5484D)),
    ('Mail', Icons.mail_rounded, [Color(0xFF5AA9F6), Color(0xFF2F7CF0)], Colors.white),
    ('Kaarten', Icons.place_rounded, [Color(0xFF7FD17A), Color(0xFF3FAE5A)], Colors.white),
    ('Weer', Icons.wb_sunny_rounded, [Color(0xFF5FB3F7), Color(0xFF2D6FD8)], Colors.white),
    ('Notities', Icons.notes_rounded, [Color(0xFFFFF6C8), Color(0xFFFDE68A)], Color(0xFFA16207)),
    ('Muziek', Icons.music_note_rounded, [Color(0xFFFB7185), Color(0xFFE11D48)], Colors.white),
    ('Camera', Icons.photo_camera_rounded, [Color(0xFFD1D5DB), Color(0xFF9CA3AF)], Color(0xFF1F2937)),
    ('BijbelStudie', null, [Color(0xFF152229), Color(0xFF152229)], Colors.white),
    ('Klok', Icons.schedule_rounded, [Color(0xFF111111), Color(0xFF111111)], Colors.white),
    ('Rekenmachine', Icons.calculate_rounded, [Color(0xFF4B5563), Color(0xFF1F2937)], Colors.white),
    ('Foto\'s', Icons.local_florist_rounded, [Color(0xFFFFFFFF), Color(0xFFFFFFFF)], Color(0xFFF59E0B)),
    ('Instellingen', Icons.settings_rounded, [Color(0xFF9CA3AF), Color(0xFF6B7280)], Colors.white),
  ];

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(
      fontFamily: 'Inter',
      fontSize: 8.5,
      color: Colors.white,
      shadows: [Shadow(color: Color(0x59000000), blurRadius: 2, offset: Offset(0, 1))],
    );
    return ClipRect(
      child: Stack(
        children: [
          Align(
            alignment: Alignment.topCenter,
            child: Container(
              width: 304,
              height: 640,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C1E),
                borderRadius: BorderRadius.circular(54),
                border: Border.all(color: const Color(0xFF3A3A3C), width: 1.5),
                boxShadow: const [
                  BoxShadow(color: Color(0x59111827), blurRadius: 48, spreadRadius: -16, offset: Offset(0, 24)),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(44),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-0.6, -1),
                      end: Alignment(0.6, 1),
                      stops: [0, 0.3, 0.62, 1],
                      colors: [Color(0xFFF3C9A9), Color(0xFFDCA1A0), Color(0xFFA995C6), Color(0xFF6F8FC7)],
                    ),
                  ),
                  child: Stack(
                    children: [
                      // Dynamic Island.
                      Positioned(
                        top: 10,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            width: 86,
                            height: 25,
                            decoration: BoxDecoration(
                              color: Colors.black,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                      const Positioned(
                        top: 14,
                        left: 30,
                        child: Text(
                          '9:41',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const Positioned(
                        top: 14,
                        right: 24,
                        child: Row(
                          children: [
                            Icon(Icons.signal_cellular_alt_rounded, size: 13, color: Colors.white),
                            SizedBox(width: 4),
                            Icon(Icons.wifi_rounded, size: 13, color: Colors.white),
                            SizedBox(width: 4),
                            Icon(Icons.battery_full_rounded, size: 15, color: Colors.white),
                          ],
                        ),
                      ),
                      const Positioned(
                        top: 50,
                        left: 17,
                        right: 17,
                        height: 117,
                        // The real medium widget (338 x 158), scaled to the
                        // drawn phone - as the home screen shows it.
                        child: FittedBox(
                          child: SizedBox(
                            width: 338,
                            height: 158,
                            child: VerseWidgetCard(
                              photoAsset: 'assets/images/daytext/120.jpg',
                              reference: 'Psalmen 119:105 SV',
                              text: 'Uw woord is een lamp voor mijn voet, en een licht voor mijn pad.',
                            ),
                          ),
                        ),
                      ),
                      const Positioned(
                        top: 171,
                        left: 0,
                        right: 0,
                        child: Text('BijbelStudie', textAlign: TextAlign.center, style: label),
                      ),
                      Positioned(
                        top: 196,
                        left: 17,
                        right: 17,
                        child: GridView.count(
                          crossAxisCount: 4,
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 14,
                          childAspectRatio: 0.85,
                          children: [
                            for (final app in _apps)
                              Column(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(11),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: app.$3,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: app.$2 == null
                                        ? Image.asset('assets/images/app_icon.png', fit: BoxFit.cover)
                                        : Icon(app.$2, size: 22, color: app.$4),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(app.$1, style: label, maxLines: 1),
                                ],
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
          // Fade the cut-off phone into the page.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 120,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.75],
                    colors: [AppTheme.paper.withValues(alpha: 0), AppTheme.paper],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Stel mijn widget in". Android can pin the widget straight onto the home
/// screen; iOS cannot, so it shows the three steps to add it by hand.
Future<void> showWidgetSetup(BuildContext context, WidgetRef ref) async {
  // Refresh what the widget shows before it is added.
  await ref.read(verseWidgetSyncProvider).syncNow();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    final pinned = await ref.read(verseWidgetSyncProvider).requestPin();
    if (pinned) return;
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppTheme.paperRaised,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) {
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      final steps = ios
          ? const [
              'Ga naar je beginscherm en houd een lege plek ingedrukt tot de apps gaan wiebelen.',
              'Tik linksboven op Wijzig en dan op Voeg widget toe.',
              'Zoek BijbelStudie, kies een formaat en tik op Voeg widget toe.',
            ]
          : const [
              'Houd een lege plek op je beginscherm ingedrukt.',
              'Tik op Widgets.',
              'Zoek BijbelStudie en sleep de widget naar je beginscherm.',
            ];
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Zo zet je de widget neer', style: onboardingHeading()),
              const SizedBox(height: 20),
              for (var i = 0; i < steps.length; i++) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppTheme.tealTint, shape: BoxShape.circle),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontFamily: AppTheme.sansFontName,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.tealStrong,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(steps[i], style: onboardingSub)),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              const SizedBox(height: 10),
              OnboardingCta(label: 'Begrepen', onPressed: () => Navigator.of(context).pop()),
            ],
          ),
        ),
      );
    },
  );
}
