/// Which strings a reader sees, and what they are called in the dictionary.
library;

import 'package:analyzer/dart/ast/ast.dart';

/// The admin stays Dutch; previews, drawings and generated lesson titles hold
/// no interface text (titles are content per language, see docs/i18n/STAND.md).
final _skip = RegExp(r'^lib/(i18n/|core/preview/|features/admin/|features/learn/present/path_art/)|\.g\.dart$');
bool skipFile(String rel) => _skip.hasMatch(rel);

/// lib/features/learn/present/path_view.dart -> learn.path_view
String prefixOf(String rel) => rel
    .replaceFirst(RegExp(r'^lib/(features/)?'), '')
    .replaceFirst(RegExp(r'\.dart$'), '')
    .split('/')
    .where((s) => !const {'present', 'data', 'domain'}.contains(s))
    .join('.');

const _accents = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'í': 'i', 'ï': 'i', 'î': 'i', //
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'ñ': 'n',
};
String _plain(String s) => s.toLowerCase().split('').map((c) => _accents[c] ?? c).join();

String slug(String text) {
  final words = _plain(text.replaceAll(RegExp(r'\{\w+\}'), ' ')).split(RegExp('[^a-z0-9]+')).where((w) => w.isNotEmpty);
  final s = words.take(6).join('-');
  if (s.isEmpty) return 'tekst';
  return (s.length > 48 ? s.substring(0, 48) : s).replaceFirst(RegExp(r'-$'), '');
}

const _reserved = {
  'toString', 'length', 'toInt', 'round', 'ceil', 'floor', 'trim', 'toLowerCase', 'toUpperCase', 'toStringAsFixed', 'padLeft', //
  'first', 'last', 'value', 'widget', 'state', 'true', 'false', 'null', 'const', 'isEmpty', 'isNotEmpty', 'join', 'abs', 'max', 'min',
};

/// A readable name for the place in the sentence. Bible books and references
/// must end up as book/ref/reference/passage: `tr` shows those in the reader's
/// language.
String paramName(Expression e, Set<String> taken) {
  final src = e.toSource();
  var base = 'x';
  final strings = RegExp(r"'([^'$]*[A-Za-zÀ-ÿ]{2}[^'$]*)'").allMatches(src).map((m) => m[1]!).toList();
  if (strings.isNotEmpty) {
    final words = _plain(strings.last).split(RegExp('[^a-z0-9]+')).where((w) => w.isNotEmpty).take(2).toList();
    base = words.first + words.skip(1).map((w) => w[0].toUpperCase() + w.substring(1)).join();
    if (RegExp('^[0-9]').hasMatch(base)) base = 'n$base';
    if (RegExp(r'^(book|bookName|ref|reference|passage)\d*$').hasMatch(base)) base = '${base}Text';
  } else {
    final bare = src.replaceAll(RegExp("'[^']*'"), ' ');
    final ids = RegExp(r'[A-Za-z_]\w*').allMatches(bare).map((m) => m[0]!).where((w) => !_reserved.contains(w)).toList();
    if (ids.isNotEmpty) {
      var id = ids.last;
      if (RegExp(r'^(name|label|title|display\w*)$').hasMatch(id) && ids.length > 1 && RegExp(r'[bB]ook$').hasMatch(ids[ids.length - 2])) {
        id = 'book';
      }
      id = id.replaceFirst(RegExp('^_+'), '').replaceFirst(RegExp('^(get|format|to)(?=[A-Z])'), '');
      if (RegExp(r'(Book|BookName)$').hasMatch(id)) id = 'book';
      if (RegExp(r'(Reference|Ref)$').hasMatch(id)) id = 'reference';
      if (id.isNotEmpty) base = id[0].toLowerCase() + id.substring(1);
    }
  }
  var name = base;
  for (var n = 2; taken.contains(name); n++) {
    name = '$base$n';
  }
  return name;
}

enum Verdict { text, code, doubt }

final _word = RegExp(
  r'(^|[^\p{L}])(de|het|een|je|jij|jouw|van|en|is|niet|met|voor|deze|dit|dat|wat|nog|lees|naar|op|te|of|als|bij|hier|geen|meer|alle|uit|'
  r'om|aan|kan|kun|wil|zijn|wordt|hebt|heb|heeft|door|over|nu|dag|dagen|vers|les|lessen|boek|opslaan|sluiten|terug|verder|annuleren|'
  r'probeer|opnieuw|laden|bezig|in|er|ze|zij|wij|we|mijn|maar|want|dan|waar|wie|hoe|al|ook|wel|tot|hoofdstukken|hoofdstuk|resultaat|'
  r'verwijderen|verwijderd|lezen|gelezen|beschikbaar|boeken|per|vrienden|vriend|iets|blokkeren|afgerond|doel|vraag|poging|notities|gratis|'
  r'opgeslagen|later|eerder|beloningen|geen|onbeperkt|bewaard|bestudeerd|voltooid|verdiend|week|weken|maand|maanden|doet|studies)(?=$|[^\p{L}])',
  unicode: true,
  caseSensitive: false,
);

/// Single lower-case words that are shown. Any other one is a value ("weekly").
final _single = {
  ...('dag dagen vriesdag vriesdagen les lessen vers verzen boek boeken hoofdstuk hoofdstukken woord woorden tekst teksten minuut minuten '
          'min uur maand maanden jaar week weken lid leden groep groepen vriend vrienden notitie notities markering markeringen onderwerp '
          'onderwerpen beoordeling beoordelingen gelezen goed bekijk verdiend standaard en of nu de vandaag gisteren morgen gratis onbekend keer '
          'vraag vragen antwoord antwoorden studie studies persoon personen reactie reacties seconde seconden punt punten fout fouten '
          'nog van op met door vandaag open klaar bezig nieuw nieuwe lezer lezers keren regel regels track tracks nummer nummers '
          'resultaat resultaten item items bericht berichten hoofdstukje deel delen stap stappen verwijzing verwijzingen per '
          'opgeslagen verwijderd voorwaarden privacybeleid afgerond reeks actief proefdagen nodig geen ken anders zondagen artikel artikelen '
          'formulier formulieren gebed gebeden belijdenis belijdenissen zondag onbeperkt')
      .split(' '),
};

const books = {
  'Genesis', 'Exodus', 'Leviticus', 'Numeri', 'Deuteronomium', 'Jozua', 'Richteren', 'Ruth', '1 Samuël', '2 Samuël', '1 Koningen', //
  '2 Koningen', '1 Kronieken', '2 Kronieken', 'Ezra', 'Nehemia', 'Esther', 'Job', 'Psalmen', 'Psalm', 'Spreuken', 'Prediker', 'Hooglied',
  'Jesaja', 'Jeremia', 'Klaagliederen', 'Ezechiël', 'Daniël', 'Hosea', 'Joël', 'Amos', 'Obadja', 'Jona', 'Micha', 'Nahum', 'Habakuk',
  'Zefanja', 'Haggaï', 'Zacharia', 'Maleachi', 'Mattheüs', 'Markus', 'Lukas', 'Johannes', 'Handelingen', 'Romeinen', '1 Korinthe',
  '2 Korinthe', 'Galaten', 'Efeziërs', 'Filippenzen', 'Kolossenzen', '1 Thessalonicenzen', '2 Thessalonicenzen', '1 Timotheüs',
  '2 Timotheüs', 'Titus', 'Filémon', 'Hebreeën', 'Jakobus', '1 Petrus', '2 Petrus', '1 Johannes', '2 Johannes', '3 Johannes', 'Judas',
  'Openbaring',
};

/// Typefaces, native names and developer texts.
const _code = {
  'Inter', 'Lora', 'Geist Mono', 'VerseWidget', 'VerseWidgetProvider', 'token read', 'refresh token read', 'token recheck', 'post-auth route', //
  'Unexpected chapter payload', 'Unexpected cross-reference payload', 'daily-goal: no goal', '(none)', 'NL',
};

bool hasLetters(String s) => RegExp(r'\p{L}{2,}', unicode: true).hasMatch(s);

/// Methods whose arguments are for the machine.
final _codeCall = RegExp(
  r'^(debugPrint|print|log|_log|logEvent|track\w*|_track\w*|contains|containsKey|startsWith|endsWith|indexOf|lastIndexOf|split|replaceAll\w*|'
  r'replaceFirst\w*|RegExp|ValueKey|Key|ObjectKey|PageStorageKey|GlobalKey|Uri|parse|tryParse|get|post|put|patch|delete|getString|setString|'
  r'getBool|setBool|getInt|setInt|getStringList|setStringList|remove|read|go|push|goNamed|pushNamed|pushReplacement|fromEnvironment|'
  r'MethodChannel|EventChannel|invokeMethod|invokeMapMethod|execute|rawQuery|query|insert|update|assert|StateError|ArgumentError|UnsupportedError|'
  r'UnimplementedError|FlutterError|compareTo|timeout|asset|svg|AssetImage|AssetSource|ColorFilter|svgIcon|tr)$',
);
final _codeParam = RegExp(
  r'^(key|id|\w+Id|event|eventName|slug|route|\w*[rR]oute|path|url|\w*Url|uri|asset|\w*Asset|fontFamily|family|package|heroTag|tag|debugLabel|'
  r'restorationId|restorationScopeId|identifier|icon|iconName|art|medalArt|type|kind|source|surface|status|platform|locale|language|lang|method|'
  r'artist|performer|table|where|orderBy|columns|column|payload|sound|group\w*Key|semanticsIdentifier|scheme|host|code|token|theme|mode|feature|trigger|placement)$',
);
final _textParam = RegExp(
  r'^(data|text|label|title|subtitle|message|msg|hint\w*|labelText|helperText|errorText|counterText|prefixText|suffixText|tooltip|semantic\w*|'
  r'semantics\w*|body|description|caption|cta\w*|heading|eyebrow|kicker|note|lead|confirm\w*|cancel\w*|empty\w*|content|placeholder|detail|'
  r'explanation|question|button\w*|action\w*|footer|header|hintText|value|summary)$',
);

/// Is this string something a reader sees, or a value the code works with?
Verdict judge(StringLiteral node, String text) {
  final t = text.trim();
  if (books.contains(t)) return Verdict.code;
  final sentence = !RegExp(r'^[/#@]\w').hasMatch(t) && t.contains(' ') && _word.hasMatch(t) && !t.contains('://');
  if (RegExp(r'^(https?:|mailto:|tel:|/|#|@|\.|assets/|package:|\?|&)').hasMatch(t) && !sentence) return Verdict.code;
  if (RegExp(r'^[\w.-]+\.(png|jpg|svg|webp|wav|mp3|json|mp4|ttf|db|com|io|nl|org)$').hasMatch(t)) return Verdict.code;
  // "30-dagenreeks"
  if (RegExp(r'^\d+-dag').hasMatch(t)) return Verdict.text;
  if (RegExp(r'^[a-z0-9]+([_.:/-][a-z0-9]*)+$').hasMatch(t)) return Verdict.code;
  if (RegExp(r'^[a-z]+([A-Z][a-z0-9]*)+$').hasMatch(t)) return Verdict.code;
  if (RegExp(r'^(CREATE|SELECT|DELETE|INSERT|UPDATE|ALTER|DROP|PRAGMA) ').hasMatch(t)) return Verdict.code;
  if (RegExp(r'^\[\w+\]|^<|^X-[A-Z]|^[A-Z]{4}$|^[A-Z][A-Z0-9]*_[A-Z0-9_]+$|^\w+\($|^[A-Z]\w+\(\w* ').hasMatch(t) || RegExp(r'^(Bearer|Basic)( |$)').hasMatch(t) || _code.contains(t)) return Verdict.code;

  final method = node.thisOrAncestorOfType<MethodDeclaration>();
  if (method?.name.lexeme == 'toString' && RegExp(r'^\w+(\(|:)').hasMatch(t)) return Verdict.code;

  // ['nl', 'en']: languages, not the word "en".
  if (RegExp(r'^[a-z]{2}$').hasMatch(text) && node.parent is ListLiteral) return Verdict.code;

  bool? shown;
  AstNode child = node;
  for (var n = node.parent; n != null && shown == null; child = n, n = n.parent) {
    if (n is ParenthesizedExpression || n is ListLiteral || n is SpreadElement || n is AdjacentStrings || n is StringInterpolation) continue;
    if (n is SetOrMapLiteral || n is ForElement) continue;
    if (n is InterpolationExpression) continue;
    if (n is ConditionalExpression) {
      if (child == n.condition) return Verdict.code;
      continue;
    }
    if (n is IfElement) {
      if (child == n.expression) return Verdict.code;
      continue;
    }
    if (n is BinaryExpression) {
      final op = n.operator.lexeme;
      if (op == '??' || op == '+') continue;
      return Verdict.code;
    }
    if (n is MapLiteralEntry) {
      if (child == n.key) return Verdict.code;
      // {'reason': 'x'} goes to a server or a store more often than to a reader.
      continue;
    }
    if (n is AssertStatement || n is AssertInitializer) return Verdict.code;
    if (n is IndexExpression || n is ConstantPattern || n is SwitchCase || n is Annotation) return Verdict.code;
    if (n is ArgumentList || n is NamedArgument) {
      final call = n is ArgumentList ? n.parent! : n.parent?.parent ?? n;
      final name = switch (call) {
        MethodInvocation(:final methodName) => methodName.name,
        InstanceCreationExpression(:final constructorName) => constructorName.type.name.lexeme,
        // `debugPrint` is a variable that holds a function.
        FunctionExpressionInvocation(:final function) => function.toSource(),
        _ => '',
      };
      if (_codeCall.hasMatch(name)) return Verdict.code;
      if (call is MethodInvocation && RegExp(r'^(Analytics|_?analytics|_?prefs|_?storage|Uri|jsonEncode)').hasMatch(call.target?.toSource() ?? '')) {
        return Verdict.code;
      }
      final param = n is NamedArgument
          ? n.name.lexeme
          : (child is Expression ? child.correspondingParameter?.name : null) ?? '';
      if (_codeParam.hasMatch(param)) return Verdict.code;
      if (_textParam.hasMatch(param)) shown = true;
      break;
    }
    break;
  }

  // `$n hoofdstuk${n == 1 ? '' : 'ken'}`: half a word, but a word.
  if (RegExp(r'^\p{Ll}{2,4}$', unicode: true).hasMatch(t) && _insideText(node)) return Verdict.text;

  final single = RegExp(r'^[\p{Ll}\d_]+$', unicode: true).hasMatch(t);
  // `$name verwijderen`: one word, but beside something.
  if (single && text != t && shown == true && _word.hasMatch(text)) return Verdict.text;
  if (single) return _single.contains(t) ? Verdict.text : (shown == true ? Verdict.doubt : Verdict.code);
  if (shown == true) return Verdict.text;
  if (_word.hasMatch(text)) return Verdict.text;
  if (RegExp(r'^[A-Z0-9_]+$').hasMatch(t)) return Verdict.doubt;
  if (RegExp(r'^\p{Lu}', unicode: true).hasMatch(t) && RegExp(r'\p{Ll}{2}|\s', unicode: true).hasMatch(t)) return Verdict.text;
  return Verdict.doubt;
}

bool _insideText(AstNode node) {
  if (node.parent is! ConditionalExpression && node.parent is! ParenthesizedExpression) return false;
  final outer = node.thisOrAncestorOfType<StringInterpolation>();
  return outer != null && _word.hasMatch(outer.toSource());
}

/// Places where Dart only accepts a constant: these need a hand.
bool mustStayConst(AstNode node) {
  for (AstNode? n = node, child; n != null; child = n, n = n.parent) {
    if (n is FunctionBody) return false;
    if (n is FormalParameterDefaultClause || n is EnumConstantArguments || n is Annotation) return true;
    if (n is ConstantPattern || n is SwitchCase) return true;
    if (n is ConstructorInitializer) {
      final c = n.thisOrAncestorOfType<ConstructorDeclaration>();
      return c?.constKeyword != null;
    }
    if (n is FieldDeclaration && !n.isStatic && child is VariableDeclarationList) {
      final owner = n.parent?.parent ?? n.parent;
      final ctors = owner == null ? const <ConstructorDeclaration>[] : _ctors(n);
      return ctors.any((c) => c.constKeyword != null);
    }
  }
  return false;
}

/// An enum argument, default value or super call for a parameter called
/// `...Key`: it takes the key itself, and a getter translates it.
bool takesKey(StringLiteral node) {
  AstNode child = node;
  for (var n = node.parent; n != null; child = n, n = n.parent) {
    if (n is ParenthesizedExpression || n is ConditionalExpression) continue;
    if (n is NamedArgument) return n.name.lexeme.endsWith('Key');
    if (n is ArgumentList) return (child as Expression).correspondingParameter?.name?.endsWith('Key') ?? false;
    if (n is FormalParameterDefaultClause) return (n.parent as FormalParameter).name?.lexeme.endsWith('Key') ?? false;
    return false;
  }
  return false;
}

Iterable<ConstructorDeclaration> _ctors(FieldDeclaration f) {
  final cls = f.thisOrAncestorOfType<ClassDeclaration>();
  if (cls == null) return const [];
  return cls.body.members.whereType<ConstructorDeclaration>();
}