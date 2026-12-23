import 'package:flutter/material.dart';

/// The dark wash between photo and text, as the design draws it: darker at the
/// eyebrow and behind the action row, lighter where the verse sits.
class DailyVersePhotoScrim extends StatelessWidget {
  const DailyVersePhotoScrim({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x85000000), Color(0x66000000), Color(0x9E000000)],
          stops: [0, 0.45, 1],
        ),
      ),
    );
  }
}
