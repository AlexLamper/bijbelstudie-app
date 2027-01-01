import 'package:flutter/material.dart';

import '../../notes/domain/note_models.dart';
import '../../studies/data/study_models.dart';
import 'profile_stats.dart';
import '../../../i18n/format.dart';
import '../../../i18n/i18n.dart';

/// What produced an entry in the activity feed.
enum ProfileActivityKind { highlight, note, study, badge }

/// The filter bar above the feed.
enum ProfileActivityFilter { all, highlights, notes, studies, badges }

extension ProfileActivityFilterX on ProfileActivityFilter {
  String get label => switch (this) {
    ProfileActivityFilter.all => tr('profile.profile_activity.alle-activiteit'),
    ProfileActivityFilter.highlights => tr('profile.profile_activity.markeringen'),
    ProfileActivityFilter.notes => tr('profile.profile_activity.notities'),
    ProfileActivityFilter.studies => tr('profile.profile_activity.bijbelstudies'),
    ProfileActivityFilter.badges => tr('profile.profile_activity.beloningen'),
  };

  IconData get icon => switch (this) {
    ProfileActivityFilter.all => Icons.history_rounded,
    ProfileActivityFilter.highlights => Icons.brush_outlined,
    ProfileActivityFilter.notes => Icons.edit_note_outlined,
    ProfileActivityFilter.studies => Icons.auto_stories_outlined,
    ProfileActivityFilter.badges => Icons.military_tech_outlined,
  };

  /// The empty-state heading. Written out rather than derived from [label],
  /// which would read as "Nog geen alle activiteit".
  String get emptyTitle => switch (this) {
    ProfileActivityFilter.all => tr('profile.profile_activity.nog-geen-activiteit'),
    ProfileActivityFilter.highlights => tr('profile.profile_activity.nog-geen-markeringen'),
    ProfileActivityFilter.notes => tr('profile.profile_activity.nog-geen-notities'),
    ProfileActivityFilter.studies => tr('profile.profile_activity.nog-geen-bijbelstudies'),
    ProfileActivityFilter.badges => tr('profile.profile_activity.nog-geen-beloningen'),
  };

  /// The empty-state line for this tab. The feed is assembled locally, so an
  /// empty tab means the account genuinely has nothing of that kind.
  String get emptyLine => switch (this) {
    ProfileActivityFilter.all =>
      tr('profile.profile_activity.zodra-je-markeert-notities-schrijft-of'),
    ProfileActivityFilter.highlights =>
      tr('profile.profile_activity.houd-een-vers-ingedrukt-in-de'),
    ProfileActivityFilter.notes =>
      tr('profile.profile_activity.houd-een-vers-ingedrukt-in-de-2'),
    ProfileActivityFilter.studies =>
      tr('profile.profile_activity.start-een-bijbelstudie-om-je-voortgang'),
    ProfileActivityFilter.badges =>
      tr('profile.profile_activity.lees-markeer-en-schrijf-notities-om'),
  };

  bool matches(ProfileActivityKind kind) => switch (this) {
    ProfileActivityFilter.all => true,
    ProfileActivityFilter.highlights => kind == ProfileActivityKind.highlight,
    ProfileActivityFilter.notes => kind == ProfileActivityKind.note,
    ProfileActivityFilter.studies => kind == ProfileActivityKind.study,
    ProfileActivityFilter.badges => kind == ProfileActivityKind.badge,
  };
}

/// One card in the feed.
///
/// There is no `/activity` endpoint: every entry is assembled on the device
/// from records the app already holds - highlights, notes, the study plans in
/// shared_preferences, and the badge ids on the dashboard payload. That is
/// also why nothing here carries a like or comment count: no such thing is
/// stored anywhere, so the card renders those icons as marks rather than as
/// buttons.
class ProfileActivity {
  const ProfileActivity({
    required this.id,
    required this.kind,
    required this.actionLabel,
    this.at,
    this.note,
    this.study,
    this.lessonsDone = 0,
    this.lessonsTotal = 0,
    this.badge,
  });

  final String id;
  final ProfileActivityKind kind;

  /// "markeerde een vers", "schreef een notitie", ... - the verb on the
  /// metadata row.
  final String actionLabel;

  /// Null when the source record carries no timestamp, e.g. a badge the server
  /// awarded without saying when. The card then omits the time instead of
  /// guessing one.
  final DateTime? at;

  /// Set for [ProfileActivityKind.highlight] and [ProfileActivityKind.note].
  final StudyNote? note;

  /// Set for [ProfileActivityKind.study].
  final CuratedStudy? study;
  final int lessonsDone;
  final int lessonsTotal;

  /// Set for [ProfileActivityKind.badge].
  final BadgeProgress? badge;

  double get studyProgress => lessonsTotal == 0
      ? 0
      : (lessonsDone / lessonsTotal).clamp(0.0, 1.0).toDouble();
}

/// "vandaag", "gisteren", "3 dagen geleden", then a plain date.
String formatActivityTimestamp(DateTime when, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = DateTime(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime(when.year, when.month, when.day)).inDays;

  if (days <= 0) return tr('profile.profile_activity.vandaag');
  if (days == 1) return tr('profile.profile_activity.gisteren');
  if (days < 7) return tr('profile.profile_activity.dagen-geleden', {'days': days});
  if (days < 14) return tr('profile.profile_activity.vorige-week');
  if (days < 60) return tr('profile.profile_activity.weken-geleden', {'days': days ~/ 7});

  return dayMonthShortYear(when);
}
