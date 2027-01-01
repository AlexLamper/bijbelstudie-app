import '../../../i18n/format.dart';
import '../../../i18n/i18n.dart';

/// The four milestones on the "Je Bijbel" card's bar: a quarter, half,
/// three quarters and all of the Bible's chapters.
///
/// A milestone counts as reached once the chapters read are at least its share
/// of the total, rounded up, so "a quarter" of 1189 chapters is 298 and the
/// card never celebrates at 24,98%.
enum BibleMilestone {
  quarter(25, 'dashboard.bible_milestones.een-kwart', 'dashboard.bible_milestones.een-kwart-van-de-bijbel-gelezen'),
  half(50, 'dashboard.bible_milestones.de-helft', 'dashboard.bible_milestones.de-helft-van-de-bijbel-gelezen'),
  threeQuarters(75, 'driekwart', 'dashboard.bible_milestones.driekwart-van-de-bijbel-gelezen'),
  whole(100, 'dashboard.bible_milestones.de-hele-bijbel', 'dashboard.bible_milestones.je-hebt-de-hele-bijbel-gelezen-2');

  const BibleMilestone(this.percent, this.targetKey, this.celebrationKey);

  /// 25, 50, 75 or 100.
  final int percent;

  /// What the footer counts down to: "Nog 12 hoofdstukken tot [target]".
  final String targetKey;
  String get target => tr(targetKey);

  /// The footer line on the day this milestone is crossed.
  final String celebrationKey;
  String get celebration => tr(celebrationKey);

  double get fraction => percent / 100;

  /// Chapters needed to reach this milestone out of [total].
  int chaptersNeeded(int total) => (percent * total + 99) ~/ 100;
}

/// The first milestone not yet reached with [read] of [total] chapters, or null
/// once the whole Bible is read.
BibleMilestone? nextBibleMilestone(int read, int total) {
  for (final m in BibleMilestone.values) {
    if (read < m.chaptersNeeded(total)) return m;
  }
  return null;
}

/// Chapters still to read before [nextBibleMilestone]; 0 when all are read.
int chaptersToNextMilestone(int read, int total) {
  final next = nextBibleMilestone(read, total);
  if (next == null) return 0;
  return next.chaptersNeeded(total) - read;
}

/// The footer line when nothing was just crossed.
String bibleMilestoneFooter(int read, int total) {
  final next = nextBibleMilestone(read, total);
  if (next == null) return tr('dashboard.bible_milestones.je-hebt-de-hele-bijbel-gelezen');
  final left = next.chaptersNeeded(total) - read;
  return tr('dashboard.bible_milestones.nog-tot', {'left': left, 'hoofdstukken': left == 1 ? tr('dashboard.bible_milestones.hoofdstuk') : tr('dashboard.bible_milestones.hoofdstukken'), 'target': next.target});
}

/// The highest milestone passed between [lastSeen] and [now] (both 0-100), or
/// null when none was. A reader seen for the first time ([lastSeen] null) has
/// crossed nothing: their progress is not news to them.
BibleMilestone? crossedBibleMilestone({required double? lastSeen, required double now}) {
  if (lastSeen == null) return null;
  BibleMilestone? crossed;
  for (final m in BibleMilestone.values) {
    if (lastSeen < m.percent && now >= m.percent) crossed = m;
  }
  return crossed;
}

/// The card's big number: whole percents from 10 up, one decimal below that so
/// the first chapters visibly move it, and "<0,1%" for a single chapter.
String formatBiblePercent(double pct) {
  if (pct <= 0) return '0%';
  if (pct < 0.1) return '<${localDecimal('0.1')}%';
  if (pct >= 10) return '${pct.floor()}%';
  final tenths = (pct * 10).floor();
  if (tenths % 10 == 0) return '${tenths ~/ 10}%';
  return '${localDecimal('${tenths ~/ 10}.${tenths % 10}')}%';
}
