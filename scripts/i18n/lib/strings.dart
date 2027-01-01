/// What a string literal says, and how nl.json is written as Dart.
library;

import 'package:analyzer/dart/ast/ast.dart';

/// The literal as pieces: a [String] for text, an [Expression] for `$x` / `${...}`.
/// Neighbouring text is joined, so `'a' 'b'` and `'ab'` are the same.
List<Object> partsOf(StringLiteral node) {
  final out = <Object>[];
  void text(String s) {
    if (s.isEmpty) return;
    if (out.isNotEmpty && out.last is String) {
      out.last = '${out.last}$s';
    } else {
      out.add(s);
    }
  }

  void walk(StringLiteral n) {
    switch (n) {
      case SimpleStringLiteral():
        text(n.value);
      case AdjacentStrings():
        n.strings.forEach(walk);
      case StringInterpolation():
        for (final e in n.elements) {
          if (e is InterpolationString) text(e.value);
          if (e is InterpolationExpression) out.add(e.expression);
        }
    }
  }

  walk(node);
  return out;
}

String dartString(String s) =>
    "'${s.replaceAll(r'\', r'\\').replaceAll("'", r"\'").replaceAll(r'$', r'\$').replaceAll('\n', r'\n')}'";

/// The Dutch text compiled into the app, so it is there before anything is
/// loaded and a Dutch reader never depends on an asset.
String nlSource(Map<String, String> nl) => '// Written by scripts/i18n/bin/extract.dart from assets/i18n/nl.json. Do not edit.\n'
    '// ignore_for_file: lines_longer_than_80_chars\n\n'
    'const nlTexts = <String, String>{\n'
    '${nl.entries.map((e) => '  ${dartString(e.key)}: ${dartString(e.value)},\n').join()}'
    '};\n';
