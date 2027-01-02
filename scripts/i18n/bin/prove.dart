/// Proves that the Dutch app still says, letter for letter, what it said
/// before the texts moved to the dictionary.
///
///   dart run bin/prove.dart [--from origin/main] [--list]
///
/// Takes every file of lib/ as it was at --from and as it is now, puts the text
/// of nl.json back in the place of every `tr('key', {...})`, and then compares
/// the two token by token. Left out are `const`/`final` on what can no longer be
/// constant, commas at the end of a list, comments, and `refLabel(x)` /
/// `bookLabel(x)`, which hand back x in Dutch (test_i18n in the app proves that).
///
/// A file that is the same then holds the same texts at the same places. Files
/// edited by hand cannot be token for token the same: for those every string
/// literal the old file had must still be there, and what is not is printed and
/// has to be in [accounted].
library;

import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:bijbelstudie_i18n/strings.dart';
import 'package:path/path.dart' as p;

final root = p.normalize(p.join(p.dirname(p.fromUri(Platform.script)), '../../..'));
const app = 'bijbelstudie_mobile';
final nl = (jsonDecode(File(p.join(root, app, 'assets/i18n/nl.json')).readAsStringSync()) as Map).cast<String, String>();

/// Old strings that are gone on purpose: month and day names and the order of a
/// date, which now come from lib/i18n/format.dart. `test_i18n` compares those
/// with the old code for every day of four years.
final accounted = <String>{
  for (final k in nl.keys)
    if (k.startsWith('format.')) nl[k]!,
};

/// The same for the few strings that were rewritten by hand; each is checked by
/// `test_i18n/dutch_test.dart` or is no text at all.
const rewritten = <String, List<String>>{
  // Dates, now dayMonth() and its family.
  'features/dashboard/present/dashboard_providers.dart': ['{} {} {}', '{} {} {}', '{} {}'],
  'features/friends/data/friend_models.dart': ['{} {}'],
  'features/friends/present/friend_feed_timeline.dart': ['{} {} {}'],
  'features/premium/present/pro_gift_screen.dart': ['Tot {} {} staat alles voor je open.'],
  'features/profile/domain/profile_activity.dart': ['{} {} {}'],
  'features/referral/present/invite_section.dart': ['{} {}'],
  // Numbers: the comma and the point come from the language.
  'features/dashboard/domain/bible_milestones.dart': ['<0,1%', '{},{}%'],
  'features/profile/domain/bookcase.dart': ['.'],
  'features/study/domain/lesson_models.dart': ['.', ',', 'statenvertaling', 'kingcomments_nl'],
  // refLabel() around the reference in front.
  'features/commentary/domain/commentary_note_anchor.dart': ['{} {} - {}'],
  'features/learn/present/chapter_sheet.dart': ['{} {}{}'],
  'features/studies/present/chapter_picker_sheet.dart': ['{} {}{}'],
  // Keys of a map of icons, now an enum.
  'features/premium/present/pro_celebration_screen.dart': [
    'Offline lezen', 'Alle commentaren', 'Grondtekst', 'Meer AI-vragen', 'Onbeperkt notities', 'Achtergrondmuziek', //
  ],
  // One sentence for one and one for more, instead of a Dutch "e" glued on.
  'features/dashboard/present/widgets/home_header_actions.dart': ['', 'e', 'Vriendenkring, {} nieuw{} {}'],
  // Values that differ per language, now in i18n/content.dart (the Dutch ones are
  // checked by test_i18n/languages_test.dart) or with the language as a suffix.
  'core/config/app_config.dart': ['https://www.bijbelstudie.io/api/v1', 'https://www.bijbelstudie.io', 'https://www.bijbelstudie.io/privacybeleid', 'https://www.bijbelstudie.io/algemene-voorwaarden', 'https://www.bijbelstudie.io'],
  'features/auth/data/auth_local_storage.dart': ['jwt_token', 'refresh_token'],
  'features/bible/present/bible_providers.dart': ['statenvertaling'],
  'features/dashboard/data/dashboard_models.dart': ['statenvertaling', 'statenvertaling'],
  'features/dashboard/present/widgets/daily_verse_share_image.dart': ['bijbelstudie.io/app'],
  'features/notes/domain/note_models.dart': ['statenvertaling', 'statenvertaling', 'statenvertaling'],
  'features/profile/data/profile_model.dart': ['statenvertaling', 'kingcomments_nl', 'statenvertaling', 'kingcomments_nl'],
  'features/settings/data/reading_settings.dart': ['statenvertaling', 'kingcomments_nl', 'statenvertaling', 'kingcomments_nl'],
  'features/studies/data/study_models.dart': ['statenvertaling'],
  'features/studies/data/study_plan_store.dart': ['statenvertaling'],
  // The language and the zone themselves.
  'features/onboarding/present/setup_flow_screen.dart': ['nl'],
  'features/studies/present/study_settings_sheet.dart': ['nl', 'nl', 'nl'],
  'features/study/data/context_repository.dart': ['nl'],
  'core/notifications/notification_schedule.dart': ['Europe/Amsterdam'],
  'main.dart': ['nl', 'NL', 'nl', 'NL'],
};

final _usedKeys = <String>{};

void main(List<String> args) {
  final i = args.indexOf('--from');
  final from = i < 0 ? 'origin/main' : args[i + 1];
  final old = _git(['ls-tree', '-r', '--name-only', from, '$app/lib']).trim().split('\n').where((f) => f.endsWith('.dart'));

  var untouched = 0, same = 0, byHand = 0, sites = 0;
  final failures = <String>[];
  final gone = <String>[];
  for (final file in old) {
    final now = File(p.join(root, file));
    if (!now.existsSync()) {
      failures.add('$file bestaat niet meer');
      continue;
    }
    final before = _git(['show', '$from:$file']);
    final after = now.readAsStringSync();
    if (before == after) {
      untouched++;
      continue;
    }
    final a = _Plain()..unit(before);
    final b = _Plain()..unit(after);
    sites += b.calls;
    failures.addAll(b.problems.map((e) => '$file: $e'));
    if (a.out.join(' ') == b.out.join(' ')) {
      same++;
      continue;
    }
    byHand++;
    final left = [...b.strings];
    final known = [...?rewritten[p.posix.relative(file, from: '$app/lib')]];
    // Strings inside another one came apart; compare those of the whole file.
    for (final s in a.strings) {
      if (left.remove(s)) continue;
      (accounted.contains(s) || known.remove(s) ? gone : failures).add('$file: ${jsonEncode(s)}');
    }
    if (args.contains('--list')) print('met de hand bewerkt: $file');
  }
  final unused = nl.keys.where((k) => !_usedKeys.contains(k) && !k.startsWith('format.')).toList();
  if (File(p.join(root, app, 'lib/i18n/nl.g.dart')).readAsStringSync() != nlSource(nl)) {
    failures.add('nl.g.dart loopt niet gelijk met nl.json: draai extract.dart --write');
  }

  print('$untouched bestanden onveranderd, $same op elk teken gelijk na terugzetten, $byHand met de hand bewerkt');
  print('$sites vindplaatsen van tr() vergeleken, ${_usedKeys.length} sleutels; ${unused.length} ongebruikt');
  print('${gone.length} plekken met de hand herschreven (datums, getallen, sleutels), zie [rewritten]');
  if (failures.isNotEmpty) {
    print('\n${failures.length} NIET GELIJK:');
    failures.forEach(print);
    exit(1);
  }
  print('Elke Nederlandse tekst is gelijk.');
}

String _git(List<String> args) {
  final r = Process.runSync('git', ['-C', root, ...args], stdoutEncoding: utf8, stderrEncoding: utf8);
  if (r.exitCode != 0) throw StateError('git ${args.join(' ')}: ${r.stderr}');
  return r.stdout as String;
}

/// The code as tokens, with every string in one normal form and the texts back in.
class _Plain {
  final out = <String>[];
  final strings = <String>[];
  final problems = <String>[];
  var calls = 0;

  void unit(String source) {
    final unit = parseString(content: source, featureSet: FeatureSet.latestLanguageVersion()).unit;
    for (final d in unit.directives) {
      final text = d.toSource();
      if (text.contains('i18n/i18n.dart') || text.contains('i18n/format.dart')) continue;
      out.add(text);
    }
    for (final d in unit.declarations) {
      _tokens(d, out);
    }
  }

  void _tokens(AstNode node, List<String> into) {
    // Documentation is no code.
    final start = node is AnnotatedNode ? node.firstTokenAfterCommentAndMetadata : node.beginToken;
    if (node is AnnotatedNode) {
      for (final m in node.metadata) {
        into.add(m.toSource());
      }
    }
    final specials = <int, (AstNode, int)>{};
    node.accept(_Specials((n) => specials.putIfAbsent(n.offset, () => (n, n.end))));
    for (Token? t = start; t != null && t.offset < node.end && t.type != TokenType.EOF; t = t.next) {
      final special = specials[t.offset];
      if (special != null) {
        into.add(_value(special.$1));
        while (t!.next != null && t.next!.offset < special.$2) {
          t = t.next;
        }
        continue;
      }
      if (t.keyword == Keyword.CONST || t.keyword == Keyword.FINAL) continue;
      final next = t.next?.lexeme;
      if (t.lexeme == ',' && (next == ')' || next == ']' || next == '}')) continue;
      into.add(t.lexeme);
    }
  }

  String _value(AstNode node) {
    if (node is MethodInvocation) {
      if (node.methodName.name != 'tr') return _inner(node.argumentList.arguments.first as Expression);
      return _string(_pieces(node));
    }
    final pieces = _pieces(node as Expression);
    return _string(pieces);
  }

  String _string(List<Object> pieces) {
    final text = pieces.map((e) => e is String ? e : '\u0001{${(e as _Code).source}}').join();
    strings.add(pieces.map((e) => e is String ? e : '{}').join());
    return '"$text"';
  }

  String _inner(Expression e) {
    final into = <String>[];
    _tokens(e, into);
    return into.join(' ');
  }

  /// Text and code of a literal or a tr() call.
  List<Object> _pieces(Expression node) {
    final out = <Object>[];
    void add(Object o) {
      if (o is String && out.isNotEmpty && out.last is String) {
        out.last = '${out.last}$o';
      } else if (o != '') {
        out.add(o);
      }
    }

    if (node is MethodInvocation) {
      calls++;
      final args = node.argumentList.arguments;
      final key = (args.first as SimpleStringLiteral).value;
      final text = nl[key];
      _usedKeys.add(key);
      if (text == null) {
        problems.add('sleutel $key staat niet in nl.json');
        return ['?$key'];
      }
      final params = <String, Expression>{
        if (args.length > 1)
          for (final e in (args[1] as SetOrMapLiteral).elements.cast<MapLiteralEntry>()) (e.key as SimpleStringLiteral).value: e.value,
      };
      final used = <String>{};
      text.splitMapJoin(
        RegExp(r'\{(\w+)\}'),
        onMatch: (m) {
          final e = params[m[1]];
          used.add(m[1]!);
          // Without a value the braces are what the reader (or a template) gets.
          add(e == null ? m[0]! : _Code(_inner(e)));
          return '';
        },
        onNonMatch: (s) {
          add(s);
          return '';
        },
      );
      if (params.keys.any((k) => !used.contains(k))) problems.add('$key: een veld wordt niet getoond');
      return out;
    }
    for (final part in partsOf(node as StringLiteral)) {
      if (part is String) {
        // A bare key, where Dart wants a constant.
        if (nl[part] case final text?) {
          _usedKeys.add(part);
          calls++;
          add(text);
        } else {
          add(part);
        }
      } else if (part is MethodInvocation && part.target == null && part.methodName.name == 'tr') {
        _pieces(part).forEach(add);
      } else {
        add(_Code(_inner(part as Expression)));
      }
    }
    return out;
  }
}

class _Code {
  _Code(this.source);
  final String source;
}

/// The outermost strings, tr() calls and book labels.
class _Specials extends RecursiveAstVisitor<void> {
  _Specials(this.onNode);
  final void Function(AstNode) onNode;
  @override
  void visitAdjacentStrings(AdjacentStrings node) => onNode(node);
  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) => onNode(node);
  @override
  void visitStringInterpolation(StringInterpolation node) => onNode(node);
  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null && const {'tr', 'refLabel', 'bookLabel'}.contains(node.methodName.name) &&
        // tr(labelKey), in the getter of an enum: there is no text to put back.
        (node.methodName.name != 'tr' || node.argumentList.arguments.first is SimpleStringLiteral)) {
      onNode(node);
    } else {
      super.visitMethodInvocation(node);
    }
  }
}
