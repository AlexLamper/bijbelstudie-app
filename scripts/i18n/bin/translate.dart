/// Fills a dictionary with what the website already says in that language, and
/// writes down what is left to translate.
///
///   dart run bin/translate.dart de --web <website>/lib/i18n/dict [--todo te-vertalen.json]
///   dart run bin/translate.dart de --in vertaald.json     take in finished translations
///   dart run bin/translate.dart de --check                exit 1 on a missing or broken text
///
/// A text counts as the same when it is literally the same on the website,
/// apart from the names of the places in it ({count} there, {n} here). What is
/// already in the dictionary stays. Reads and writes `assets/i18n/<language>.json`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

final dir = p.normalize(p.join(p.dirname(p.fromUri(Platform.script)), '../../../bijbelstudie_mobile/assets/i18n'));
final place = RegExp(r'\{(\w+)\}');

Map<String, String> read(String path) =>
    File(path).existsSync() ? (jsonDecode(File(path).readAsStringSync()) as Map).cast<String, String>() : {};
void save(String path, Map<String, Object?> map) {
  final sorted = {for (final k in map.keys.toList()..sort()) k: map[k]};
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(sorted)}\n');
}

List<String> places(String s) => [for (final m in place.allMatches(s)) m[1]!];
String shape(String s) => s.replaceAll(place, '{}');

/// [translated] with the website's place names changed into ours, in the order
/// in which the two Dutch texts have them. Null when that cannot be done.
String? rename(String translated, List<String> theirs, List<String> ours) {
  if (theirs.toSet().length != theirs.length || theirs.length != ours.length) return null;
  final to = Map.fromIterables(theirs, ours);
  if (places(translated).any((n) => !to.containsKey(n))) return null;
  return translated.replaceAllMapped(place, (m) => '{${to[m[1]]}}');
}

void main(List<String> args) {
  String? option(String name) {
    final i = args.indexOf(name);
    return i < 0 ? null : args[i + 1];
  }

  final locale = args.first;
  final path = p.join(dir, '$locale.json');
  final nl = read(p.join(dir, 'nl.json'));
  final done = read(path)..removeWhere((key, _) => !nl.containsKey(key));

  if (option('--in') case final file?) {
    read(file).forEach((key, text) {
      if (nl.containsKey(key) && text.trim().isNotEmpty) done[key] = text;
    });
    save(path, done);
  }

  if (option('--web') case final web?) {
    final theirNl = read(p.join(web, 'nl.json'));
    final theirs = read(p.join(web, '$locale.json'));
    final byShape = <String, List<(String, String)>>{};
    theirNl.forEach((key, text) {
      final translated = theirs[key];
      if (translated != null && translated.trim().isNotEmpty) (byShape[shape(text)] ??= []).add((text, translated));
    });
    var found = 0;
    nl.forEach((key, text) {
      if (done.containsKey(key)) return;
      final votes = <String, int>{};
      for (final (source, translated) in byShape[shape(text)] ?? const <(String, String)>[]) {
        final ours = rename(translated, places(source), places(text));
        if (ours != null) votes[ours] = (votes[ours] ?? 0) + 1;
      }
      if (votes.isEmpty) return;
      // The website may say one thing in two ways; the one it uses most wins.
      done[key] = votes.entries.reduce((a, b) => b.value > a.value ? b : a).key;
      found++;
    });
    save(path, done);
    print('$found teksten overgenomen van de website');
  }

  final missing = {for (final e in nl.entries) if (!done.containsKey(e.key)) e.key: e.value};
  final broken = [
    for (final e in done.entries)
      if (!places(nl[e.key]!).toSet().containsAll(places(e.value)) || !places(e.value).toSet().containsAll(places(nl[e.key]!)))
        e.key,
  ];
  if (option('--todo') case final todo?) save(todo, missing);
  print('$locale: ${done.length} van ${nl.length} klaar, ${missing.length} te vertalen '
      '(${missing.values.toSet().length} verschillende), ${broken.length} met verkeerde velden');
  broken.forEach(print);
  if (args.contains('--check') && (missing.isNotEmpty || broken.isNotEmpty)) exit(1);
}
