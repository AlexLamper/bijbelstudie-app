import '../../../i18n/i18n.dart';

/// Pro that was given and not opened yet, from `/api/v1/me` `proGift` (website
/// `lib/proGift.ts`): a week or month from the admin screen, or the week of an
/// invite link, which names the other person.
class ProGift {
  const ProGift({
    required this.span,
    required this.count,
    required this.until,
    this.from,
  });

  /// `week` or `month`.
  final String span;
  final int count;
  final DateTime until;
  final ProGiftFrom? from;

  /// "1 maand Pro", "2 weken Pro".
  String get title => switch ((span, count)) {
    ('week', 1) => tr('premium.pro_gift.1-week-pro'),
    ('week', _) => tr('premium.pro_gift.weken-pro', {'count': count}),
    (_, 1) => tr('premium.pro_gift.1-maand-pro'),
    _ => tr('premium.pro_gift.maanden-pro', {'count': count}),
  };

  static ProGift? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final span = json['span'];
    final until = DateTime.tryParse(json['until'] as String? ?? '');
    if ((span != 'week' && span != 'month') || until == null) return null;
    return ProGift(
      span: span as String,
      count: (json['count'] as num?)?.toInt() ?? 1,
      until: until.toLocal(),
      from: ProGiftFrom.fromJson(json['from']),
    );
  }
}

/// The other person of an invite week.
class ProGiftFrom {
  const ProGiftFrom({
    required this.name,
    required this.invitedMe,
    required this.both,
    this.image,
  });

  /// First name only.
  final String name;
  final String? image;

  /// True: this reader used their link. False: they used this reader's.
  final bool invitedMe;

  /// Both of them really got a week.
  final bool both;

  static ProGiftFrom? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final role = json['role'];
    if (role != 'inviter' && role != 'friend') return null;
    return ProGiftFrom(
      name: json['name'] as String? ?? tr('premium.pro_gift.een-vriend'),
      image: json['image'] as String?,
      invitedMe: role == 'inviter',
      both: json['both'] == true,
    );
  }
}
