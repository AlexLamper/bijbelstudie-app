/// Moves the Dutch interface text out of the Dart code into
/// `assets/i18n/nl.json` and puts `tr('key', {...})` in its place.
///
///   dart run bin/extract.dart                 list what is still hard-coded, exit 1 if anything
///   dart run bin/extract.dart --write         rewrite the files
///   dart run bin/extract.dart --doubt         also list the strings it left alone but that look like text
///
/// Run it from `scripts/i18n`, after `flutter pub get` in `bijbelstudie_mobile`.
/// Re-runnable on purpose: `main` keeps getting plain Dutch text. After a merge
/// run it again and only the new text moves. nl.json holds the exact characters
/// that stood in the code, and `bin/prove.dart` proves it.
///
/// `// i18n-ignore` on the line itself or the line above leaves a string alone,
/// `// i18n-off` ... `// i18n-on` a whole stretch. `// i18n-text` on a line says
/// that its string is text, although the file also compares with that word.
/// Where Dart wants a constant (an enum argument, a default value) the text goes
/// in as its key, provided the parameter's name ends in `Key`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:bijbelstudie_i18n/rules.dart';
import 'package:bijbelstudie_i18n/strings.dart';
import 'package:path/path.dart' as p;

final app = p.normalize(p.join(p.dirname(p.fromUri(Platform.script)), '../../../bijbelstudie_mobile'));
final nlFile = File(p.join(app, 'assets/i18n/nl.json'));
final nlDart = File(p.join(app, 'lib/i18n/nl.g.dart'));

late final Map<String, String> dict;
final byPrefix = <String, Map<String, String>>{};
final report = <String>[];
final manual = <String>{};
final doubt = <String>[];

/// Const variables that hold text and so cannot stay const.
final tainted = <Element>{};

Future<void> main(List<String> args) async {
  final write = args.contains('--write');
  dict = nlFile.existsSync()
      ? (jsonDecode(nlFile.readAsStringSync()) as Map).cast<String, String>()
      : {};
  dict.forEach((key, text) => (byPrefix[key.substring(0, key.lastIndexOf('.'))] ??= {})[text] = key);

  final collection = AnalysisContextCollection(includedPaths: [p.join(app, 'lib')]);
  final units = <ResolvedUnitResult>[];
  for (final context in collection.contexts) {
    for (final file in context.contextRoot.analyzedFiles().toList()..sort()) {
      if (!file.endsWith('.dart')) continue;
      if (skipFile(p.relative(file, from: app))) continue;
      final unit = await context.currentSession.getResolvedUnit(file);
      if (unit is ResolvedUnitResult) units.add(unit);
    }
  }

  final files = [for (final unit in units) _File(unit)];
  for (final file in files) {
    file.findTexts();
  }
  // A const that refers to a const that holds text has to go too, across files.
  for (var before = -1; before != tainted.length;) {
    before = tainted.length;
    for (final file in files) {
      file.taint();
    }
  }
  var changed = 0;
  for (final file in files) {
    if (file.texts.isEmpty && file.hot.isEmpty && file.keys.isEmpty) continue;
    changed++;
    final out = file.rewrite();
    if (write) File(file.path).writeAsStringSync(out);
  }

  if (args.contains('--doubt')) {
    print('Overgeslagen, maar lijkt op tekst:');
    doubt.forEach(print);
    print('');
  }
  if (manual.isNotEmpty) {
    print('Met de hand te doen (waarde en tekst tegelijk, of een plek die const moet blijven):');
    manual.forEach(print);
    print('');
  }
  if (!write) {
    report.forEach(print);
    print('\n${report.length} vaste teksten in $changed bestanden');
    exit(report.isEmpty ? 0 : 1);
  }
  final sorted = _usedOnly(collection);
  nlFile.parent.createSync(recursive: true);
  nlFile.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(sorted)}\n');
  nlDart.writeAsStringSync(nlSource(sorted));
  // The other languages drop what Dutch dropped; bin/translate.dart fills them.
  for (final f in nlFile.parent.listSync().whereType<File>()) {
    if (!f.path.endsWith('.json') || p.equals(f.path, nlFile.path)) continue;
    final other = (jsonDecode(f.readAsStringSync()) as Map)..removeWhere((key, _) => !sorted.containsKey(key));
    f.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(other)}\n');
  }
  print('${report.length} teksten verplaatst uit $changed bestanden; nl.json heeft nu ${sorted.length} sleutels');
}

/// Text that left the code leaves the dictionary too.
Map<String, String> _usedOnly(AnalysisContextCollection collection) {
  final used = <String>{};
  final key = RegExp(r"'((?:[a-z][A-Za-z0-9_]*\.)+[a-z0-9-]+)'");
  for (final f in Directory(p.join(app, 'lib')).listSync(recursive: true).whereType<File>()) {
    if (f.path.endsWith('.dart') && f.path != nlDart.path) {
      used.addAll(key.allMatches(f.readAsStringSync()).map((m) => m[1]!));
    }
  }
  final keys = dict.keys.where((k) => used.contains(k) || k.startsWith('format.')).toList()..sort();
  return {for (final k in keys) k: dict[k]!};
}

String keyFor(String prefix, String text) {
  final known = byPrefix[prefix] ??= {};
  if (known[text] case final key?) return key;
  final base = '$prefix.${slug(text)}';
  var key = base;
  for (var n = 2; dict.containsKey(key); n++) {
    key = '$base-$n';
  }
  dict[key] = text;
  return known[text] = key;
}

class _Edit {
  _Edit(this.from, this.to, this.text);
  final int from, to;
  final String text;
}

class _File {
  _File(this.unit);

  final ResolvedUnitResult unit;
  final texts = <StringLiteral>{};

  /// Texts that become a bare key, see [takesKey].
  final keys = <StringLiteral>{};
  final hot = <Expression>{};
  final _edits = <_Edit>[];
  final _constDone = <AstNode>{};

  String get path => unit.path;
  String get source => unit.content;
  String get rel => p.relative(path, from: app);
  late final prefix = prefixOf(rel);
  String at(AstNode n) => '$rel:${unit.lineInfo.getLocation(n.offset).lineNumber}';

  /// Line numbers between `// i18n-off` and `// i18n-on` (or the end of the file).
  late final Set<int> _off = () {
    final out = <int>{};
    var off = false;
    for (final (i, line) in _lines.indexed) {
      if (line.contains('// i18n-off')) off = true;
      if (line.contains('// i18n-on')) off = false;
      if (off) out.add(i);
    }
    return out;
  }();

  bool ignored(AstNode n) {
    final lines = _lines;
    final line = unit.lineInfo.getLocation(n.offset).lineNumber - 1;
    return _off.contains(line) || lines[line].contains('i18n-ignore') || (line > 0 && lines[line - 1].contains('i18n-ignore'));
  }

  bool _marked(AstNode n) => _lines[unit.lineInfo.getLocation(n.offset).lineNumber - 1].contains('i18n-text');

  late final _lines = source.split('\n');

  void findTexts() {
    final compared = _Compared();
    unit.unit.accept(compared);
    final finder = _Strings();
    unit.unit.accept(finder);
    for (final node in finder.found) {
      final parts = partsOf(node);
      final plain = parts.map((e) => e is String ? e : '\u0001').join();
      if (!hasLetters(plain.replaceAll('\u0001', ' '))) continue;
      if (ignored(node)) continue;
      // Text inside the ${...} of a text that moves, moves along with it.
      final verdict = judge(node, plain.replaceAll('\u0001', ' '));
      if (verdict != Verdict.text) {
        if (verdict == Verdict.doubt) doubt.add('${at(node)}  ${plain.replaceAll('\u0001', '{}')}');
        continue;
      }
      if (compared.values.contains(plain) && !_marked(node)) {
        manual.add('${at(node)}  waarde: $plain');
        continue;
      }
      if (takesKey(node)) {
        keys.add(node);
        continue;
      }
      if (mustStayConst(node)) {
        manual.add('${at(node)}  const-plek: $plain');
        continue;
      }
      texts.add(node);
      _taintOwner(node);
    }
  }

  void taint() {
    final v = _References((id) {
      final element = _variable(id.element);
      if (element == null || !tainted.contains(element)) return;
      if (hot.contains(id) || !(_inConst(id) || mustStayConst(id))) return;
      if (mustStayConst(id)) {
        manual.add('${at(id)}  const-plek verwijst naar tekst: ${id.name}');
        return;
      }
      hot.add(id);
      _taintOwner(id);
    });
    unit.unit.accept(v);
  }

  void _taintOwner(AstNode node) {
    for (AstNode? n = node; n != null; n = n.parent) {
      if (n is VariableDeclaration && (n.parent as VariableDeclarationList).isConst) {
        final element = n.declaredFragment?.element;
        if (element != null) tainted.add(element);
        return;
      }
      if (n is FunctionBody) return;
    }
  }

  String rewrite() {
    for (final node in [...texts, ...hot]) {
      if (_inConst(node)) _dropConst(node);
    }
    for (final node in texts) {
      // Nested inside another text: rendered with it.
      if (_outerText(node) != null) continue;
      _edits.add(_Edit(node.offset, node.end, _call(node)));
    }
    for (final node in keys) {
      final text = partsOf(node).join();
      report.add('${at(node)}  $text');
      _edits.add(_Edit(node.offset, node.end, "'${keyFor(prefix, text)}'"));
    }
    var out = _apply(0, source.length);
    if ((texts.isNotEmpty || keys.isNotEmpty) && !RegExp(r"import '[^']*i18n/i18n\.dart'").hasMatch(source)) {
      final import = "import '${p.posix.relative('lib/i18n/i18n.dart', from: p.posix.dirname(rel))}';\n";
      final imports = unit.unit.directives.whereType<ImportDirective>().toList();
      final parts = unit.unit.directives.whereType<PartOfDirective>();
      if (parts.isNotEmpty) {
        manual.add('$rel  is een "part of": zet de import in het hoofdbestand');
      } else if (imports.isNotEmpty) {
        // Everything before the first directive keeps its place, so the import goes right after the last one.
        var end = imports.last.end;
        final inserted = _edits.where((e) => e.from < end).fold<int>(0, (n, e) => n + e.text.length - (e.to - e.from));
        end += inserted;
        out = '${out.substring(0, end)}\n${import.trimRight()}${out.substring(end)}';
      } else {
        final first = unit.unit.declarations.first;
        final offset = first.documentationComment?.offset ?? first.offset;
        out = '${out.substring(0, offset)}$import\n${out.substring(offset)}';
      }
    }
    return out;
  }

  StringLiteral? _outerText(AstNode node) {
    for (var n = node.parent; n != null; n = n.parent) {
      if (n is StringLiteral && texts.contains(n)) return n;
    }
    return null;
  }

  String _call(StringLiteral node) {
    final params = <String, String>{};
    final text = StringBuffer();
    for (final part in partsOf(node)) {
      if (part is String) {
        text.write(part);
        continue;
      }
      final e = part as Expression;
      final name = paramName(e, params.keys.toSet());
      params[name] = _render(e);
      text.write('{$name}');
    }
    final value = text.toString();
    report.add('${at(node)}  ${value.replaceAll('\n', r'\n')}');
    final args = params.entries.map((e) => "'${e.key}': ${e.value}").join(', ');
    return "tr('${keyFor(prefix, value)}'${args.isEmpty ? '' : ', {$args}'})";
  }

  /// The source of an expression with the texts inside it already replaced.
  String _render(Expression e) {
    final inner = <_Edit>[];
    final finder = _Strings();
    e.accept(finder);
    for (final s in finder.found) {
      if (!texts.contains(s)) continue;
      var nested = false;
      for (AstNode? n = s.parent; n != null && n != e.parent; n = n.parent) {
        if (n is StringLiteral && texts.contains(n)) nested = true;
      }
      if (!nested) inner.add(_Edit(s.offset, s.end, _call(s)));
    }
    return _applyEdits(e.offset, e.end, inner);
  }

  String _apply(int from, int to) => _applyEdits(from, to, _edits);

  String _applyEdits(int from, int to, List<_Edit> edits) {
    edits.sort((a, b) => a.from != b.from ? a.from - b.from : a.to - b.to);
    final out = StringBuffer();
    var at = from;
    for (final e in edits) {
      if (e.from < at) throw StateError('overlappende wijziging in $rel bij ${e.from}');
      out
        ..write(source.substring(at, e.from))
        ..write(e.text);
      at = e.to;
    }
    out.write(source.substring(at, to));
    return out.toString();
  }

  // ── const ────────────────────────────────────────────────────────────────

  bool _inConst(AstNode node) {
    for (AstNode? n = node.parent; n != null; n = n.parent) {
      if (n is InstanceCreationExpression && n.keyword?.keyword == Keyword.CONST) return true;
      if (n is TypedLiteral && n.constKeyword != null) return true;
      if (n is DotShorthandConstructorInvocation && n.constKeyword != null) return true;
      if (n is VariableDeclarationList) return n.isConst;
      if (n is FunctionBody || n is ConstructorInitializer) return false;
      if (n is FieldDeclaration) return false;
    }
    return false;
  }

  /// Takes `const` off everything around [node], and puts it on the parts next
  /// to it that can keep it, so nothing else is rebuilt more often than before.
  void _dropConst(AstNode node) {
    final chain = <AstNode>[];
    for (AstNode? n = node.parent; n != null; n = n.parent) {
      if (n is FunctionBody || n is FieldDeclaration || n is TopLevelVariableDeclaration) break;
      if (n is VariableDeclarationList) {
        if (n.isConst && _constDone.add(n)) {
          final k = n.keyword!;
          _edits.add(_Edit(k.offset, k.end, 'final'));
        }
        break;
      }
      chain.add(n);
    }
    var outermost = -1;
    for (var i = 0; i < chain.length; i++) {
      if (_constKeyword(chain[i]) != null) outermost = i;
    }
    if (_constList(node)) outermost = chain.length - 1;
    for (var i = 0; i <= outermost; i++) {
      final n = chain[i];
      if (!_constDone.add(n)) continue;
      final k = _constKeyword(n);
      if (k != null) _edits.add(_Edit(k.offset, k.next!.offset, ''));
      _keepConstBeside(n);
    }
  }

  bool _constList(AstNode node) {
    final list = node.thisOrAncestorOfType<VariableDeclarationList>();
    if (list == null || !list.isConst) return false;
    for (AstNode? n = node; n != list; n = n!.parent) {
      if (n is FunctionBody) return false;
    }
    return true;
  }

  Token? _constKeyword(AstNode n) => switch (n) {
        InstanceCreationExpression(:final keyword?) when keyword.keyword == Keyword.CONST => keyword,
        TypedLiteral(:final constKeyword?) => constKeyword,
        DotShorthandConstructorInvocation(:final constKeyword?) => constKeyword,
        _ => null,
      };

  bool _isHot(AstNode n) =>
      texts.any((t) => t.offset >= n.offset && t.end <= n.end) || hot.any((t) => t.offset >= n.offset && t.end <= n.end);

  void _keepConstBeside(AstNode n) {
    for (final child in n.childEntities.whereType<AstNode>()) {
      _keepConst(child);
    }
  }

  void _keepConst(AstNode n) {
    if (n is TypeAnnotation || n is ConstructorName || n is TypeArgumentList || n is StringLiteral) return;
    if (_isHot(n)) {
      // The chain itself is handled by _dropConst; only plain wrappers are looked into here.
      if (n is ArgumentList || n is NamedArgument || n is MapLiteralEntry) return;
      return;
    }
    if (n is InstanceCreationExpression || n is TypedLiteral) {
      if (_constKeyword(n) == null && _constDone.add(n)) _edits.add(_Edit(n.offset, n.offset, 'const '));
      return;
    }
    if (n is DotShorthandConstructorInvocation) return;
    _keepConstBeside(n);
  }
}

PropertyInducingElement? _property(Element? e) =>
    e is PropertyAccessorElement ? e.variable : (e is PropertyInducingElement ? e : null);
Element? _variable(Element? e) => e is LocalVariableElement ? e : _property(e);

class _References extends RecursiveAstVisitor<void> {
  _References(this.onId);
  final void Function(SimpleIdentifier) onId;
  @override
  void visitSimpleIdentifier(SimpleIdentifier node) => onId(node);
}

/// Every string, adjacent ones as one, strings inside `${...}` as well.
class _Strings extends RecursiveAstVisitor<void> {
  final found = <StringLiteral>[];
  @override
  void visitAdjacentStrings(AdjacentStrings node) {
    found.add(node);
    for (final s in node.strings) {
      if (s is StringInterpolation) s.visitChildren(this);
    }
  }

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) => found.add(node);
  @override
  void visitStringInterpolation(StringInterpolation node) {
    found.add(node);
    node.visitChildren(this);
  }

  @override
  void visitImportDirective(ImportDirective node) {}
  @override
  void visitExportDirective(ExportDirective node) {}
  @override
  void visitPartDirective(PartDirective node) {}
  @override
  void visitPartOfDirective(PartOfDirective node) {}
  @override
  void visitAnnotation(Annotation node) {}
}

/// Strings that are compared with somewhere in the file: those are values.
class _Compared extends RecursiveAstVisitor<void> {
  final values = <String>{};
  void _add(Expression e) {
    if (e is SimpleStringLiteral) values.add(e.value);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    if (node.operator.type == TokenType.EQ_EQ || node.operator.type == TokenType.BANG_EQ) {
      _add(node.leftOperand);
      _add(node.rightOperand);
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitConstantPattern(ConstantPattern node) {
    _add(node.expression);
    super.visitConstantPattern(node);
  }

  @override
  void visitSwitchCase(SwitchCase node) {
    _add(node.expression);
    super.visitSwitchCase(node);
  }
}
