/// The XP curve: how much XP a level takes. The same numbers as the server
/// (`lib/gamification.ts` in the website repo), so a grant applied locally and
/// the next fetch agree. Change both in one pass or not at all.
library;

import 'dart:math' as math;

/// Total XP at which `level` starts: `50·(L-1)·L`.
int xpForLevel(int level) => level <= 1 ? 0 : 50 * (level - 1) * level;

int levelForXp(num xp) {
  var level = 1;
  while (level < 200 && xp >= xpForLevel(level + 1)) {
    level += 1;
  }
  return level;
}

/// Level plus the fraction of it already earned: 3.25 is a quarter into 3.
double positionForXp(num xp) {
  final safe = math.max(0.0, xp.isFinite ? xp.toDouble() : 0.0);
  final level = levelForXp(safe);
  final from = xpForLevel(level);
  final span = math.max(1, xpForLevel(level + 1) - from);
  return level + ((safe - from) / span).clamp(0.0, 1.0);
}
