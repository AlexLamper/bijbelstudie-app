/// The app shows [all] only (Dec 2026): too few readers for a list per month.
enum RankingPeriod {
  month('month'),
  all('all');

  const RankingPeriod(this.query);
  final String query;
}

/// One reader on the list. [name] is a first name and an initial; the server
/// never sends more.
class RankingEntry {
  const RankingEntry({
    required this.rank,
    required this.id,
    required this.name,
    required this.xp,
    this.image,
    this.isMe = false,
    this.pro = false,
    this.xpToNext,
  });

  final int rank;
  final String id;
  final String name;
  final String? image;
  final int xp;
  final bool isMe;

  /// Pro from any source; the server does not say which.
  final bool pro;

  /// Only on `me`.
  final int? xpToNext;

  factory RankingEntry.fromJson(Map<String, dynamic> json, {bool me = false}) =>
      RankingEntry(
        rank: (json['rank'] as num?)?.toInt() ?? 0,
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        image: json['image']?.toString(),
        xp: (json['xp'] as num?)?.toInt() ?? 0,
        isMe: me || json['isMe'] == true,
        pro: json['pro'] == true,
        xpToNext: (json['xpToNext'] as num?)?.toInt(),
      );
}

class Ranking {
  const Ranking({
    required this.participating,
    required this.rows,
    this.total = 0,
    this.label = '',
    this.me,
  });

  final bool participating;
  final int total;
  final String label;

  /// The top of the list, at most 50.
  final List<RankingEntry> rows;

  /// Null for a reader who does not take part.
  final RankingEntry? me;

  factory Ranking.fromJson(Map<String, dynamic> json) => Ranking(
        participating: json['participating'] == true,
        total: (json['total'] as num?)?.toInt() ?? 0,
        label: json['label']?.toString() ?? '',
        rows: [
          for (final row in (json['rows'] as List?) ?? const [])
            RankingEntry.fromJson(row as Map<String, dynamic>),
        ],
        me: json['me'] is Map<String, dynamic>
            ? RankingEntry.fromJson(json['me'] as Map<String, dynamic>, me: true)
            : null,
      );
}

/// 1120 -> "1.120".
String rankingPoints(int xp) =>
    '$xp'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
