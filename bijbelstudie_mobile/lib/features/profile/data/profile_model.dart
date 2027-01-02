import '../../premium/domain/personal_plan.dart';
import '../../../i18n/content.dart';
import '../../premium/domain/pro_gift.dart';

/// Reading preferences, mirroring `User.preferences` on the backend.
///
/// Field names and the value scales (`base`, `relaxed`, ...) match
/// `lib/preferenceClasses.ts` on the website, so a setting changed on the
/// phone reads back correctly in the browser.
class ReadingPreferences {
  final String? _translation;
  final String? _commentary;
  String get translation => _translation ?? content.defaultBible;
  String get commentary => _commentary ?? content.defaultCommentary;
  final String fontSize;
  final String fontFamily;
  final String lineHeight;
  final String letterSpacing;
  final bool highContrast;
  final bool showVerseNumbers;

  const ReadingPreferences({
    String? translation,
    String? commentary,
    this.fontSize = 'base',
    this.fontFamily = 'serif',
    this.lineHeight = 'relaxed',
    this.letterSpacing = 'normal',
    this.highContrast = false,
    this.showVerseNumbers = true,
  })  : _translation = translation,
        _commentary = commentary;

  factory ReadingPreferences.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const <String, dynamic>{};
    return ReadingPreferences(
      translation: data['translation'] as String? ?? content.defaultBible,
      commentary: data['commentary'] as String? ?? content.defaultCommentary,
      fontSize: data['fontSize'] as String? ?? 'base',
      fontFamily: data['fontFamily'] as String? ?? 'serif',
      lineHeight: data['lineHeight'] as String? ?? 'relaxed',
      letterSpacing: data['letterSpacing'] as String? ?? 'normal',
      highContrast: data['highContrast'] as bool? ?? false,
      showVerseNumbers: data['showVerseNumbers'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
    'translation': translation,
    'commentary': commentary,
    'fontSize': fontSize,
    'fontFamily': fontFamily,
    'lineHeight': lineHeight,
    'letterSpacing': letterSpacing,
    'highContrast': highContrast,
    'showVerseNumbers': showVerseNumbers,
  };

  ReadingPreferences copyWith({
    String? translation,
    String? commentary,
    String? fontSize,
    String? fontFamily,
    String? lineHeight,
    String? letterSpacing,
    bool? highContrast,
    bool? showVerseNumbers,
  }) {
    return ReadingPreferences(
      translation: translation ?? this.translation,
      commentary: commentary ?? this.commentary,
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      lineHeight: lineHeight ?? this.lineHeight,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      highContrast: highContrast ?? this.highContrast,
      showVerseNumbers: showVerseNumbers ?? this.showVerseNumbers,
    );
  }
}

/// `GET /api/v1/me`. Verified against the running backend, not inferred from
/// the route name.
class ProfileModel {
  final String id;
  final String name;
  final String email;
  final String? image;
  final bool isPro;
  final String? proSource;
  final DateTime? proExpiresAt;

  /// Server-side admin flag. Shown-or-hidden only; see [User.isAdmin].
  final bool isAdmin;
  final ReadingPreferences preferences;

  /// The reverse trial (Pro on the first three active days), or null on an
  /// account created before it. Additive on `/api/v1/me`.
  final ReverseTrial? trial;

  /// What this account may do right now; null from a server that predates it.
  final AccountLimits? limits;

  /// Pro that was given and not opened yet; null almost always.
  final ProGift? proGift;

  /// The response this was parsed from, kept so the Profiel tab can be cached
  /// to disk and rendered on the first frame of a cold start
  /// (`core/data/payload_cache.dart`). Null for anything built by hand.
  final Map<String, dynamic>? raw;

  const ProfileModel({
    required this.id,
    required this.name,
    required this.email,
    this.image,
    required this.isPro,
    this.proSource,
    this.proExpiresAt,
    this.isAdmin = false,
    this.preferences = const ReadingPreferences(),
    this.raw,
    this.trial,
    this.limits,
    this.proGift,
  });

  /// Pro only because of the reverse trial: nothing was bought, so the app may
  /// offer to buy (unlike [isProFromWeb]).
  bool get isProFromTrial => isPro && proSource == 'trial';

  /// Pro bought outside the App Store. Apple's multiplatform exception lets
  /// these users keep access; the app must not try to sell to them.
  bool get isProFromWeb => isPro && (proSource == 'stripe' || proSource == 'admin');

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    final expires = json['proExpiresAt'] as String?;
    return ProfileModel(
      raw: json,
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      image: json['image'] as String?,
      isPro: json['isPro'] as bool? ?? false,
      proSource: json['proSource'] as String?,
      proExpiresAt: expires == null ? null : DateTime.tryParse(expires),
      isAdmin: json['isAdmin'] as bool? ?? false,
      preferences: ReadingPreferences.fromJson(
        json['preferences'] as Map<String, dynamic>?,
      ),
      trial: ReverseTrial.fromJson(json['trial']),
      limits: AccountLimits.fromJson(json['limits']),
      proGift: ProGift.fromJson(json['proGift']),
    );
  }
}
