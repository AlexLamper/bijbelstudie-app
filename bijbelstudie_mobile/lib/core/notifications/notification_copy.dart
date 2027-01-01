import 'notification_service.dart' show NotifType, RenderedVariant;
import '../../i18n/i18n.dart';

/// One un-personalised line. Tokens are `{study} {lesson} {streak} {name}
/// {book} {done} {target} {n} {verse} {reference}` (`RETENTION_PLAN.md` §5).
class VariantTemplate {
  const VariantTemplate(this.id, this.title, this.body);

  final String id;
  final String title;
  final String body;

  bool get isTokenFree => !title.contains('{') && !body.contains('{');
}

/// Fills `{tokens}`; a template that needs a token we do not have falls back to
/// the first token-free line in the same pool (§5). Never returns a string with
/// an unresolved `{token}` in it.
RenderedVariant renderVariant(
  NotifType type,
  VariantTemplate template,
  Map<String, String?> tokens,
) {
  final pool = notificationCopy[type] ?? const [];

  String? fill(String input) {
    var out = input;
    final needed = RegExp(r'\{(\w+)\}')
        .allMatches(input)
        .map((m) => m.group(1)!)
        .toSet();
    for (final key in needed) {
      final value = tokens[key];
      if (value == null || value.trim().isEmpty) return null; // missing token
      out = out.replaceAll('{$key}', value.trim());
    }
    return out;
  }

  final title = fill(template.title);
  final body = fill(template.body);
  if (title != null && body != null) {
    return RenderedVariant(variantId: template.id, title: title, body: body);
  }

  final safe = pool.firstWhere(
    (t) => t.isTokenFree,
    orElse: () => VariantTemplate('fallback', tr('core.notifications.notification_copy.even-tijd-voor-het-woord'),
        tr('core.notifications.notification_copy.een-paar-minuten-is-genoeg')),
  );
  return RenderedVariant(variantId: safe.id, title: safe.title, body: safe.body);
}

/// The milestones' words. The daily ones are built from facts, in
/// `daily_slots.dart`.
final Map<NotifType, List<VariantTemplate>> notificationCopy = {
  NotifType.milestone: [
    VariantTemplate('ms1', tr('core.notifications.notification_copy.dagen-op-rij'),
        tr('core.notifications.notification_copy.een-mooie-gewoonte-aan-het-worden')),
    VariantTemplate('ms2', tr('core.notifications.notification_copy.een-week-volgehouden'),
        tr('core.notifications.notification_copy.7-dagen-met-het-woord-iets')),
    VariantTemplate('ms3', tr('core.notifications.notification_copy.14-dagen'),
        tr('core.notifications.notification_copy.twee-weken-trouw-laten-wij-niet')),
    VariantTemplate('ms4', tr('core.notifications.notification_copy.30-dagen'),
        tr('core.notifications.notification_copy.een-maand-lang-elke-dag-even')),
    VariantTemplate('ms5', tr('core.notifications.notification_copy.afgerond'),
        tr('core.notifications.notification_copy.je-hebt-de-laatste-les-gedaan')),
    VariantTemplate('ms6', tr('core.notifications.notification_copy.uitgelezen'),
        tr('core.notifications.notification_copy.helemaal-doorgelezen-op-naar-het-volgende')),
    VariantTemplate('ms7', tr('core.notifications.notification_copy.100-dagen'),
        tr('core.notifications.notification_copy.honderd-dagen-wat-klein-begon-is')),
    VariantTemplate('ms8', tr('core.notifications.notification_copy.nieuwe-beloning-verdiend'),
        tr('core.notifications.notification_copy.er-staat-een-nieuwe-mijlpaal-op')),
  ],
};
