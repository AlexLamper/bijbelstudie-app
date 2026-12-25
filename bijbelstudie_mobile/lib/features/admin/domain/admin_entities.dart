/// Entities behind the admin screen.
///
/// Every field mirrors a key of the website's admin API one for one, so the
/// phone reports the same numbers as `/admin` in the browser. See
/// `lib/adminStats.ts`, `lib/adminInsights.ts` and `lib/adminUsers.ts` in the
/// backend repo.
///
/// Counts are nullable on purpose: `/api/v1/admin/stats` degrades per query and
/// sends `null` for a figure it could not read, naming it in
/// [AdminStats.degraded]. Null means "unknown" and must render as a dash -
/// never as 0, which reads as a real measurement.
library;

int? _int(dynamic value) => (value as num?)?.toInt();

double? _double(dynamic value) => (value as num?)?.toDouble();

DateTime? _date(dynamic value) {
  final raw = value as String?;
  if (raw == null || raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toLocal();
}

/// The `users` block of `/api/v1/admin/stats`.
class AdminUserStats {
  const AdminUserStats({
    this.total,
    this.premium,
    this.paying,
    this.stripeSubscribers,
    this.storeSubscribers,
    this.trials,
    this.trialsCancelled,
    this.comped,
    this.admins,
    this.newLast24h,
    this.newLast7d,
    this.newLast30d,
    this.activeStreak,
    this.premiumPercent,
  });

  final int? total;

  /// Everyone with access, however they got it.
  final int? premium;

  /// Everyone somebody actually pays for - the subscriber number.
  final int? paying;

  final int? stripeSubscribers;
  final int? storeSubscribers;

  /// Running free trials (Stripe and stores), and how many already cancelled.
  final int? trials;
  final int? trialsCancelled;

  /// Access granted without payment: the App Store review account, admin
  /// grants. Never folded into revenue.
  final int? comped;

  final int? admins;
  final int? newLast24h;
  final int? newLast7d;
  final int? newLast30d;
  final int? activeStreak;
  final double? premiumPercent;

  factory AdminUserStats.fromJson(Map<String, dynamic> json) {
    return AdminUserStats(
      total: _int(json['total']),
      premium: _int(json['premium']),
      paying: _int(json['paying']),
      stripeSubscribers: _int(json['stripeSubscribers']),
      storeSubscribers: _int(json['storeSubscribers']),
      trials: _int(json['trials']),
      trialsCancelled: _int(json['trialsCancelled']),
      comped: _int(json['comped']),
      admins: _int(json['admins']),
      newLast24h: _int(json['newLast24h']),
      newLast7d: _int(json['newLast7d']),
      newLast30d: _int(json['newLast30d']),
      activeStreak: _int(json['activeStreak']),
      premiumPercent: _double(json['premiumPercent']),
    );
  }
}

/// The `billing` block - the card that has to make a billing problem loud.
class AdminBillingStats {
  const AdminBillingStats({
    this.byStatus,
    this.withBillingIssue,
    this.cancelAtPeriodEnd,
    this.paused,
    this.possiblyMissedWebhooks,
    this.monthlySubscribers,
    this.annualSubscribers,
    this.unknownInterval,
  });

  /// Stripe subscription status to count. Null when the aggregation itself
  /// failed; an all-zero table would be indistinguishable from a quiet product.
  final Map<String, int>? byStatus;

  final int? withBillingIssue;
  final int? cancelAtPeriodEnd;
  final int? paused;

  /// Accounts with a Stripe customer but no subscription state: a checkout
  /// whose result was never written back. Every one is worth investigating.
  final int? possiblyMissedWebhooks;

  final int? monthlySubscribers;
  final int? annualSubscribers;
  final int? unknownInterval;

  factory AdminBillingStats.fromJson(Map<String, dynamic> json) {
    final raw = json['byStatus'] as Map<String, dynamic>?;
    return AdminBillingStats(
      byStatus: raw == null
          ? null
          : {
              for (final entry in raw.entries)
                entry.key: (entry.value as num?)?.toInt() ?? 0,
            },
      withBillingIssue: _int(json['withBillingIssue']),
      cancelAtPeriodEnd: _int(json['cancelAtPeriodEnd']),
      paused: _int(json['paused']),
      possiblyMissedWebhooks: _int(json['possiblyMissedWebhooks']),
      monthlySubscribers: _int(json['monthlySubscribers']),
      annualSubscribers: _int(json['annualSubscribers']),
      unknownInterval: _int(json['unknownInterval']),
    );
  }
}

/// The `revenue` block. Euro amounts, already divided by 100 server-side.
///
/// [mrrEur]/[arrEur] are Stripe (web) alone. [totalMrrEur]/[totalArrEur] are
/// Stripe + App Store/Play (RevenueCat) combined, exactly like the website's
/// /beheer page; [store] is the RevenueCat half on its own.
class AdminRevenueStats {
  const AdminRevenueStats({
    this.mrrEur,
    this.arrEur,
    this.totalMrrEur,
    this.totalArrEur,
    this.priceEur,
    this.annualPriceEur,
    this.store = const AdminStoreRevenue(),
  });

  final double? mrrEur;
  final double? arrEur;
  final double? totalMrrEur;
  final double? totalArrEur;
  final double? priceEur;
  final double? annualPriceEur;
  final AdminStoreRevenue store;

  /// The headline MRR: all channels once RevenueCat is wired up, otherwise
  /// Stripe alone (the server already falls back the same way).
  double? get headlineMrrEur => totalMrrEur ?? (store.configured ? null : mrrEur);
  double? get headlineArrEur => totalArrEur ?? (store.configured ? null : arrEur);

  factory AdminRevenueStats.fromJson(Map<String, dynamic> json) {
    final storeJson = json['store'];
    return AdminRevenueStats(
      mrrEur: _double(json['mrrEur']),
      arrEur: _double(json['arrEur']),
      totalMrrEur: _double(json['totalMrrEur']),
      totalArrEur: _double(json['totalArrEur']),
      priceEur: _double(json['priceEur']),
      annualPriceEur: _double(json['annualPriceEur']),
      store: storeJson is Map<String, dynamic>
          ? AdminStoreRevenue.fromJson(storeJson)
          : const AdminStoreRevenue(),
    );
  }
}

/// `revenue.store`: App Store + Play figures straight from RevenueCat. Gross,
/// before Apple's and Google's commission. `configured` false means no keys.
class AdminStoreRevenue {
  const AdminStoreRevenue({
    this.configured = false,
    this.mrrEur,
    this.revenueEur,
    this.revenuePeriod,
    this.activeSubscriptions,
    this.activeTrials,
  });

  final bool configured;
  final double? mrrEur;
  final double? revenueEur;
  final String? revenuePeriod;
  final int? activeSubscriptions;
  final int? activeTrials;

  factory AdminStoreRevenue.fromJson(Map<String, dynamic> json) {
    return AdminStoreRevenue(
      configured: json['configured'] as bool? ?? false,
      mrrEur: _double(json['mrrEur']),
      revenueEur: _double(json['revenueEur']),
      revenuePeriod: json['revenuePeriod'] as String?,
      activeSubscriptions: _int(json['activeSubscriptions']),
      activeTrials: _int(json['activeTrials']),
    );
  }
}

/// The `content` block - notes, sessions, groups, plans.
class AdminContentStats {
  const AdminContentStats({
    this.notes,
    this.notesLast7d,
    this.readingSessions,
    this.sessionsLast7d,
    this.groups,
    this.plans,
  });

  final int? notes;
  final int? notesLast7d;
  final int? readingSessions;
  final int? sessionsLast7d;
  final int? groups;
  final int? plans;

  factory AdminContentStats.fromJson(Map<String, dynamic> json) {
    return AdminContentStats(
      notes: _int(json['notes']),
      notesLast7d: _int(json['notesLast7d']),
      readingSessions: _int(json['readingSessions']),
      sessionsLast7d: _int(json['sessionsLast7d']),
      groups: _int(json['groups']),
      plans: _int(json['plans']),
    );
  }
}

/// The client an account was made on or used on. `unknown` only appears as a
/// signup platform: an account older than the measurement.
enum ClientPlatform {
  ios('iOS'),
  android('Android'),
  web('Web');

  const ClientPlatform(this.label);

  final String label;

  static ClientPlatform? parse(dynamic value) => switch (value) {
        'ios' => ClientPlatform.ios,
        'android' => ClientPlatform.android,
        'web' => ClientPlatform.web,
        _ => null,
      };
}

/// The `platforms` block - where accounts were made and which clients they use.
/// Null maps mean the server could not read them (or is older than the block).
class AdminPlatformStats {
  const AdminPlatformStats({
    this.signups,
    this.signupsLast30d,
    this.active30d,
    this.activeAny,
    this.activeMulti,
  });

  /// Accounts per signup platform, plus `unknown`. Adds up to the total.
  final Map<String, int>? signups;
  final Map<String, int>? signupsLast30d;

  /// Accounts seen on each client in 30 days. One account on two clients
  /// counts twice; [activeMulti] is that overlap.
  final Map<ClientPlatform, int>? active30d;
  final int? activeAny;
  final int? activeMulti;

  factory AdminPlatformStats.fromJson(Map<String, dynamic> json) {
    Map<String, int>? counts(dynamic raw) => raw is Map<String, dynamic>
        ? {
            for (final key in const ['ios', 'android', 'web', 'unknown'])
              key: _int(raw[key]) ?? 0,
          }
        : null;
    final active = json['active30d'];
    return AdminPlatformStats(
      signups: counts(json['signups']),
      signupsLast30d: counts(json['signupsLast30d']),
      active30d: active is Map<String, dynamic>
          ? {for (final p in ClientPlatform.values) p: _int(active[p.name]) ?? 0}
          : null,
      activeAny: active is Map<String, dynamic> ? _int(active['any']) : null,
      activeMulti: active is Map<String, dynamic> ? _int(active['multi']) : null,
    );
  }
}

/// `GET /api/v1/admin/stats`.
class AdminStats {
  const AdminStats({
    required this.users,
    required this.billing,
    required this.revenue,
    required this.content,
    this.platforms = const AdminPlatformStats(),
    this.degraded = const [],
    this.cohorts = const AdminCohortStats(),
  });

  /// Signup-week conversion (`lib/adminCohorts.ts`, website). Empty on an
  /// older server.
  final AdminCohortStats cohorts;

  final AdminUserStats users;
  final AdminBillingStats billing;
  final AdminRevenueStats revenue;
  final AdminContentStats content;
  final AdminPlatformStats platforms;

  /// Dutch labels of the figures that could not be read. Empty when healthy.
  final List<String> degraded;

  factory AdminStats.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> block(String key) =>
        (json[key] as Map<String, dynamic>?) ?? const {};
    return AdminStats(
      users: AdminUserStats.fromJson(block('users')),
      billing: AdminBillingStats.fromJson(block('billing')),
      revenue: AdminRevenueStats.fromJson(block('revenue')),
      content: AdminContentStats.fromJson(block('content')),
      platforms: AdminPlatformStats.fromJson(block('platforms')),
      cohorts: AdminCohortStats.fromJson(block('cohorts')),
      degraded: ((json['degraded'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
    );
  }
}

/// One day of a daily series. [date] is the server's `YYYY-MM-DD` bucket.
class AdminSeriesPoint {
  const AdminSeriesPoint({required this.date, required this.count});

  final String date;
  final int count;

  factory AdminSeriesPoint.fromJson(Map<String, dynamic> json) {
    return AdminSeriesPoint(
      date: json['date'] as String? ?? '',
      count: _int(json['count']) ?? 0,
    );
  }
}

/// A page in the "most viewed" table. [visitors] is people, [views] is hits.
class AdminTopPage {
  const AdminTopPage({
    required this.key,
    required this.label,
    required this.views,
    required this.visitors,
  });

  final String key;
  final String label;
  final int views;
  final int visitors;

  factory AdminTopPage.fromJson(Map<String, dynamic> json) {
    return AdminTopPage(
      key: json['key'] as String? ?? '',
      label: json['label'] as String? ?? 'Onbekend',
      views: _int(json['views']) ?? 0,
      visitors: _int(json['visitors']) ?? 0,
    );
  }
}

/// A registered click target and how often it was pressed.
class AdminTopClick {
  const AdminTopClick({required this.target, required this.count});

  final String target;
  final int count;

  factory AdminTopClick.fromJson(Map<String, dynamic> json) {
    return AdminTopClick(
      target: json['target'] as String? ?? 'onbekend',
      count: _int(json['count']) ?? 0,
    );
  }
}

/// Page views split by who was looking.
class AdminTraffic {
  const AdminTraffic({
    required this.uniqueVisitors,
    required this.loggedInViews,
    required this.loggedOutViews,
  });

  final int uniqueVisitors;
  final int loggedInViews;
  final int loggedOutViews;

  int get totalViews => loggedInViews + loggedOutViews;

  factory AdminTraffic.fromJson(Map<String, dynamic> json) {
    return AdminTraffic(
      uniqueVisitors: _int(json['uniqueVisitors']) ?? 0,
      loggedInViews: _int(json['loggedInViews']) ?? 0,
      loggedOutViews: _int(json['loggedOutViews']) ?? 0,
    );
  }
}

/// One study's row in the engagement funnel.
class AdminStudyRow {
  const AdminStudyRow({
    required this.studyId,
    required this.title,
    required this.enrollments,
    required this.completed,
    required this.lessonsCompleted,
  });

  final String studyId;
  final String title;
  final int enrollments;
  final int completed;
  final int lessonsCompleted;

  factory AdminStudyRow.fromJson(Map<String, dynamic> json) {
    return AdminStudyRow(
      studyId: json['studyId'] as String? ?? '',
      title: json['title'] as String? ?? '',
      enrollments: _int(json['enrollments']) ?? 0,
      completed: _int(json['completed']) ?? 0,
      lessonsCompleted: _int(json['lessonsCompleted']) ?? 0,
    );
  }
}

/// The `study` block - how many people actually study.
class AdminStudyStats {
  const AdminStudyStats({
    required this.enrollmentsActive,
    required this.enrollmentsCompleted,
    required this.enrollmentsTotal,
    required this.activeStudents,
    required this.reflectionsWritten,
    required this.quizAttempts,
    required this.quizzesGraded,
    this.quizAccuracy,
    this.perStudy = const [],
  });

  final int enrollmentsActive;
  final int enrollmentsCompleted;
  final int enrollmentsTotal;
  final int activeStudents;
  final int reflectionsWritten;
  final int quizAttempts;
  final int quizzesGraded;

  /// Percentage, or null when nothing has been graded yet.
  final int? quizAccuracy;

  final List<AdminStudyRow> perStudy;

  factory AdminStudyStats.fromJson(Map<String, dynamic> json) {
    return AdminStudyStats(
      enrollmentsActive: _int(json['enrollmentsActive']) ?? 0,
      enrollmentsCompleted: _int(json['enrollmentsCompleted']) ?? 0,
      enrollmentsTotal: _int(json['enrollmentsTotal']) ?? 0,
      activeStudents: _int(json['activeStudents']) ?? 0,
      reflectionsWritten: _int(json['reflectionsWritten']) ?? 0,
      quizAttempts: _int(json['quizAttempts']) ?? 0,
      quizzesGraded: _int(json['quizzesGraded']) ?? 0,
      quizAccuracy: _int(json['quizAccuracy']),
      perStudy: ((json['perStudy'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AdminStudyRow.fromJson)
          .toList(growable: false),
    );
  }
}

/// `GET /api/v1/admin/insights?days=`.
class AdminInsights {
  const AdminInsights({
    required this.range,
    required this.signups,
    required this.notes,
    required this.readingSessions,
    required this.newSubscribers,
    required this.cancellations,
    required this.pageViews,
    required this.lessonsCompleted,
    required this.traffic,
    required this.topPages,
    required this.topClicks,
    required this.study,
  });

  /// Days covered - the server clamps to 7...365.
  final int range;

  final List<AdminSeriesPoint> signups;
  final List<AdminSeriesPoint> notes;
  final List<AdminSeriesPoint> readingSessions;
  final List<AdminSeriesPoint> newSubscribers;
  final List<AdminSeriesPoint> cancellations;
  final List<AdminSeriesPoint> pageViews;
  final List<AdminSeriesPoint> lessonsCompleted;
  final AdminTraffic traffic;
  final List<AdminTopPage> topPages;
  final List<AdminTopClick> topClicks;
  final AdminStudyStats study;

  factory AdminInsights.fromJson(Map<String, dynamic> json) {
    List<AdminSeriesPoint> series(String key) {
      return ((json[key] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AdminSeriesPoint.fromJson)
          .toList(growable: false);
    }

    return AdminInsights(
      range: _int(json['range']) ?? 30,
      signups: series('signups'),
      notes: series('notes'),
      readingSessions: series('readingSessions'),
      newSubscribers: series('newSubscribers'),
      cancellations: series('cancellations'),
      pageViews: series('pageViews'),
      lessonsCompleted: series('lessonsCompleted'),
      traffic: AdminTraffic.fromJson(
        (json['traffic'] as Map<String, dynamic>?) ?? const {},
      ),
      topPages: ((json['topPages'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AdminTopPage.fromJson)
          .toList(growable: false),
      topClicks: ((json['topClicks'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AdminTopClick.fromJson)
          .toList(growable: false),
      study: AdminStudyStats.fromJson(
        (json['study'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }
}

/// One row of `GET /api/v1/admin/users`.
class AdminAccount {
  const AdminAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.isAdmin,
    required this.subscribed,
    required this.isPro,
    required this.isComped,
    required this.storePremium,
    required this.cancelAtPeriodEnd,
    required this.hasBillingIssue,
    required this.needsReconcile,
    required this.hasStripe,
    required this.onboardingCompleted,
    required this.streak,
    required this.noteCount,
    this.image,
    this.storePremiumPlatform,
    this.storePremiumInterval,
    this.storePremiumExpiresAt,
    this.storeTrial = false,
    this.storeCancelled = false,
    this.subscriptionStatus,
    this.subscriptionInterval,
    this.currentPeriodEnd,
    this.createdAt,
    this.lastStreakDate,
    this.lastActiveAt,
    this.compedProUntil,
    this.signupPlatform,
    this.platformsSeenAt = const {},
  });

  final String id;
  final String name;
  final String email;
  final String? image;

  final bool isAdmin;

  /// The Stripe flag alone. [isPro] is the effective entitlement.
  final bool subscribed;

  final bool isPro;

  /// Pro without payment - a review account or an admin grant.
  final bool isComped;

  final bool storePremium;

  /// `apple`, `google`, or null.
  final String? storePremiumPlatform;

  /// `weekly`, `monthly`, `annual`, or null.
  final String? storePremiumInterval;
  final DateTime? storePremiumExpiresAt;
  final bool storeTrial;
  final bool storeCancelled;

  final String? subscriptionStatus;

  /// `monthly`, `annual`, or null.
  final String? subscriptionInterval;

  final DateTime? currentPeriodEnd;
  final bool cancelAtPeriodEnd;
  final bool hasBillingIssue;

  /// Stripe customer exists but no subscription state was ever written back.
  final bool needsReconcile;

  final bool hasStripe;
  final bool onboardingCompleted;
  final int streak;
  final int noteCount;
  final DateTime? createdAt;
  final DateTime? lastStreakDate;

  /// Newest sign of use on any client (server: lib/winback.ts lastActiveAt).
  final DateTime? lastActiveAt;

  /// End of a time-limited Pro grant ("1 maand Pro cadeau"), or null. The
  /// server expires it with a daily sweep, so this is the promise made, not a
  /// live entitlement check - the account can be Pro a day longer.
  final DateTime? compedProUntil;

  /// Where the account was made. Null on accounts older than the measurement.
  final ClientPlatform? signupPlatform;

  /// Last use per client. A missing key means never seen there.
  final Map<ClientPlatform, DateTime> platformsSeenAt;

  /// Made on [platform], or used there since.
  bool usesPlatform(ClientPlatform platform) =>
      signupPlatform == platform || platformsSeenAt.containsKey(platform);

  /// [platformsSeenAt] newest first.
  List<MapEntry<ClientPlatform, DateTime>> get platformsByRecency =>
      platformsSeenAt.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

  String get displayName => name.trim().isEmpty ? 'Naamloos' : name.trim();

  /// First letter, for the avatar circle.
  String get initial {
    final source = name.trim().isEmpty ? email : name.trim();
    return source.isEmpty ? '?' : source.substring(0, 1).toUpperCase();
  }

  /// Whether a free Pro month may be given. Mirrors /beheer/gebruikers on the
  /// website: never offered to an account that is already paying, because the
  /// grant writes `subscribed` and the next webhook would fight it.
  bool get canReceiveComp =>
      !storePremium && (subscriptionStatus == null || subscriptionStatus!.isEmpty);

  /// Pro given by an admin with no end date ("Pro voor altijd"): `subscribed`
  /// set by hand, no paying subscription behind it and no grant date that
  /// the server's daily sweep would act on.
  bool get hasPermanentComp =>
      subscribed && canReceiveComp && compedProUntil == null;

  factory AdminAccount.fromJson(Map<String, dynamic> json) {
    final seenAt = json['platformsSeenAt'] as Map<String, dynamic>?;
    return AdminAccount(
      id: json['_id'] as String? ?? json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      image: json['image'] as String?,
      isAdmin: json['isAdmin'] as bool? ?? false,
      subscribed: json['subscribed'] as bool? ?? false,
      isPro: json['isPro'] as bool? ?? false,
      isComped: json['isComped'] as bool? ?? false,
      storePremium: json['storePremium'] as bool? ?? false,
      storePremiumPlatform: json['storePremiumPlatform'] as String?,
      storePremiumInterval: json['storePremiumInterval'] as String?,
      storePremiumExpiresAt: _date(json['storePremiumExpiresAt']),
      storeTrial: json['storeTrial'] as bool? ?? false,
      storeCancelled: json['storeCancelled'] as bool? ?? false,
      subscriptionStatus: json['subscriptionStatus'] as String?,
      subscriptionInterval: json['subscriptionInterval'] as String?,
      currentPeriodEnd: _date(json['currentPeriodEnd']),
      cancelAtPeriodEnd: json['cancelAtPeriodEnd'] as bool? ?? false,
      hasBillingIssue: json['hasBillingIssue'] as bool? ?? false,
      needsReconcile: json['needsReconcile'] as bool? ?? false,
      hasStripe: json['hasStripe'] as bool? ?? false,
      onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
      streak: _int(json['streak']) ?? 0,
      noteCount: _int(json['noteCount']) ?? 0,
      createdAt: _date(json['createdAt']),
      lastStreakDate: _date(json['lastStreakDate']),
      lastActiveAt: _date(json['lastActiveAt']),
      compedProUntil: _date(json['compedProUntil']),
      signupPlatform: ClientPlatform.parse(json['signupPlatform']),
      platformsSeenAt: {
        for (final p in ClientPlatform.values)
          if (_date(seenAt?[p.name]) case final seen?) p: seen,
      },
    );
  }

  AdminAccount copyWith({
    bool? isAdmin,
    bool? subscribed,
    bool? isComped,
    DateTime? compedProUntil,
  }) {
    final nextAdmin = isAdmin ?? this.isAdmin;
    final nextSubscribed = subscribed ?? this.subscribed;
    // Setting `subscribed` by hand ends a grant on the server either way
    // (lib/adminUsers.ts), so a plain toggle drops the date instead of leaving
    // a dead one on the row. Passing a date is the grant itself.
    final nextCompedUntil =
        compedProUntil ?? (subscribed == null ? this.compedProUntil : null);
    return AdminAccount(
      id: id,
      name: name,
      email: email,
      image: image,
      isAdmin: nextAdmin,
      subscribed: nextSubscribed,
      // Effective Pro follows the same OR the server applies, so a toggled row
      // does not have to be re-fetched to look right.
      isPro: nextSubscribed || storePremium || nextAdmin,
      isComped: isComped ?? this.isComped,
      storePremium: storePremium,
      storePremiumPlatform: storePremiumPlatform,
      subscriptionStatus: subscriptionStatus,
      subscriptionInterval: subscriptionInterval,
      currentPeriodEnd: currentPeriodEnd,
      cancelAtPeriodEnd: cancelAtPeriodEnd,
      hasBillingIssue: hasBillingIssue,
      needsReconcile: needsReconcile,
      hasStripe: hasStripe,
      onboardingCompleted: onboardingCompleted,
      streak: streak,
      noteCount: noteCount,
      createdAt: createdAt,
      lastStreakDate: lastStreakDate,
      lastActiveAt: lastActiveAt,
      compedProUntil: nextCompedUntil,
      signupPlatform: signupPlatform,
      platformsSeenAt: platformsSeenAt,
    );
  }
}

/// One signup week of [AdminCohortStats].
class AdminCohortWeek {
  const AdminCohortWeek({
    required this.weekStart,
    required this.signups,
    required this.trialsD7,
    required this.paidD7,
    required this.paidD35,
    required this.matureD35,
    required this.revenuePerSignupD60Eur,
  });

  final DateTime? weekStart;
  final int signups;
  final int trialsD7;
  final int paidD7;
  final int paidD35;

  /// False while the cohort is under 35 days old and [paidD35] still rising.
  final bool matureD35;
  final double revenuePerSignupD60Eur;

  double? percent(int n) => signups == 0 ? null : (n / signups) * 100;

  factory AdminCohortWeek.fromJson(Map<String, dynamic> json) => AdminCohortWeek(
        weekStart: DateTime.tryParse(json['weekStart'] as String? ?? ''),
        signups: _int(json['signups']) ?? 0,
        trialsD7: _int(json['trialsD7']) ?? 0,
        paidD7: _int(json['paidD7']) ?? 0,
        paidD35: _int(json['paidD35']) ?? 0,
        matureD35: json['matureD35'] == true,
        revenuePerSignupD60Eur: _double(json['revenuePerSignupD60Eur']) ?? 0,
      );
}

/// Signup-to-paid by signup week. [recentD35Percent] is the conversion figure
/// to steer on: `premiumPercent` covers everyone since 1 December 2026 at once,
/// so it moves slowly when new users convert better.
class AdminCohortStats {
  const AdminCohortStats({
    this.weeks = const [],
    this.recentD35Percent,
    this.recentD7Percent,
    this.recentTrialD7Percent,
    this.recentRevenuePerSignupD60Eur,
  });

  final List<AdminCohortWeek> weeks;
  final double? recentD35Percent;
  final double? recentD7Percent;
  final double? recentTrialD7Percent;
  final double? recentRevenuePerSignupD60Eur;

  factory AdminCohortStats.fromJson(Map<String, dynamic> json) => AdminCohortStats(
        weeks: ((json['weeks'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AdminCohortWeek.fromJson)
            .toList(growable: false),
        recentD35Percent: _double(json['recentD35Percent']),
        recentD7Percent: _double(json['recentD7Percent']),
        recentTrialD7Percent: _double(json['recentTrialD7Percent']),
        recentRevenuePerSignupD60Eur: _double(json['recentRevenuePerSignupD60Eur']),
      );
}

/// Where a payment came in.
enum PaymentSource { stripe, appStore, playStore, store }

/// What happened to a payment. Everything but [paid] is money that did not
/// (yet) arrive, and the list says so beside the amount.
enum PaymentStatus { paid, refunded, failed, pending }

/// One row of the payment log - `GET /api/v1/admin/payments`, the same list
/// the website's `/beheer/betalingen` shows.
///
/// Website payments are read live from Stripe, including the failed and the
/// refunded ones. App Store and Play payments are the ones RevenueCat's
/// webhook has reported since that log was added, so the list reaches no
/// further back than that for them.
class AdminPayment {
  const AdminPayment({
    required this.id,
    required this.paidAt,
    required this.amountCents,
    required this.currency,
    required this.status,
    required this.source,
    required this.description,
    required this.name,
    required this.email,
    required this.sandbox,
  });

  final String id;
  final DateTime paidAt;

  /// Minor units of [currency]. Null when the store reported no amount.
  final int? amountCents;
  final String currency;
  final PaymentStatus status;
  final PaymentSource source;

  /// Dutch, one line: what this payment was for.
  final String description;
  final String name;
  final String email;

  /// A sandbox purchase (TestFlight, Play-test): no money changed hands.
  final bool sandbox;

  /// True only for money that actually arrived.
  bool get counts => status == PaymentStatus.paid && !sandbox;

  factory AdminPayment.fromJson(Map<String, dynamic> json) {
    return AdminPayment(
      id: json['id'] as String? ?? '',
      paidAt:
          DateTime.tryParse(json['paidAt'] as String? ?? '')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      amountCents: _int(json['amountCents']),
      currency: (json['currency'] as String? ?? 'EUR').toUpperCase(),
      status: switch (json['status']) {
        'refunded' => PaymentStatus.refunded,
        'failed' => PaymentStatus.failed,
        'pending' => PaymentStatus.pending,
        _ => PaymentStatus.paid,
      },
      source: switch (json['source']) {
        'stripe' => PaymentSource.stripe,
        'app_store' => PaymentSource.appStore,
        'play_store' => PaymentSource.playStore,
        _ => PaymentSource.store,
      },
      description: json['description'] as String? ?? 'Betaling',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      sandbox: json['sandbox'] == true,
    );
  }
}

/// The payment log and what, if anything, could not be read for it.
class AdminPaymentLog {
  const AdminPaymentLog({
    required this.payments,
    this.degraded = const [],
    this.storePaymentsSince,
  });

  final List<AdminPayment> payments;

  /// Dutch names of the sources that failed. Empty when healthy.
  final List<String> degraded;

  /// The oldest store payment held, so the screen can say from when the app
  /// half of the log is complete.
  final DateTime? storePaymentsSince;

  factory AdminPaymentLog.fromJson(Map<String, dynamic> json) {
    return AdminPaymentLog(
      payments: ((json['payments'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AdminPayment.fromJson)
          .toList(growable: false),
      degraded: ((json['degraded'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      storePaymentsSince: DateTime.tryParse(
        json['storePaymentsSince'] as String? ?? '',
      )?.toLocal(),
    );
  }
}
