import 'notification_service.dart' show NotifType, RenderedVariant;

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
    orElse: () => const VariantTemplate('fallback', 'Even tijd voor het Woord',
        'Een paar minuten is genoeg.'),
  );
  return RenderedVariant(variantId: safe.id, title: safe.title, body: safe.body);
}

/// The milestones' words. The daily ones are built from facts, in
/// `daily_slots.dart`.
const Map<NotifType, List<VariantTemplate>> notificationCopy = {
  NotifType.milestone: [
    VariantTemplate('ms1', '{streak} dagen op rij',
        'Een mooie gewoonte aan het worden. Blijf zoals je bezig bent.'),
    VariantTemplate('ms2', 'Een week volgehouden',
        '7 dagen met het Woord. Iets om even bij stil te staan.'),
    VariantTemplate('ms3', '14 dagen',
        "Twee weken trouw. 'Laten wij niet moede worden in het goeddoen.'"),
    VariantTemplate('ms4', '30 dagen',
        'Een maand lang elke dag even stil. Knap gedaan, {name}.'),
    VariantTemplate('ms5', '{study} afgerond',
        'Je hebt de laatste les gedaan. Neem de tijd om terug te kijken.'),
    VariantTemplate('ms6', '{book} uitgelezen',
        '{book} helemaal doorgelezen. Op naar het volgende boek.'),
    VariantTemplate('ms7', '100 dagen',
        'Honderd dagen. Wat klein begon, is nu een vast deel van je dag.'),
    VariantTemplate('ms8', 'Nieuwe beloning verdiend',
        'Er staat een nieuwe mijlpaal op je profiel.'),
  ],
};
