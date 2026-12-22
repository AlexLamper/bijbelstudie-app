import 'dart:ui';

import '../../data/learn_models.dart';
import 'art_for.dart';

/// How big a drawing is on the path, and its board in the drawing's own units.
const artSize = 128.0;

/// At least this far apart, so there is never more than about two in view.
const _apart = 285.0;
const _edge = 6.0;

/// Drawn looking left; all the others look right or straight ahead.
const _looksLeft = {'camel', 'whale', 'lion'};

/// One drawing with its place on the path.
class PlacedArt {
  const PlacedArt({
    required this.name,
    required this.rect,
    required this.lesson,
    required this.mirrored,
    required this.awake,
  });

  final String name;
  final Rect rect;

  /// Id of the lesson it belongs to.
  final String lesson;

  /// Turned round, so it looks towards the path.
  final bool mirrored;

  /// Moves and has its full colours; the ones further on wait in grey.
  final bool awake;
}

/// Picks and places the drawings. [centres] are the middles of the nodes;
/// [taken] is everything a drawing must stay clear of. Which lessons get one
/// does not depend on the open card, so opening one moves nothing but height.
List<PlacedArt> placeArt({
  required List<LearnNode> nodes,
  required List<Offset> centres,
  required List<Rect> taken,
  required double width,
  required int currentIndex,
}) {
  final lessons = [
    for (var i = 0; i < nodes.length; i++)
      if (nodes[i].kind == 'lesson') i,
  ];
  final choices = {
    for (final i in lessons) i: artForSubtitle(nodes[i].subtitle),
  };

  // Every other lesson; one with its own scene goes before a general one.
  final chosen = <(int, String)>[];
  var k = 0;
  while (k < lessons.length) {
    var pick = k;
    if (choices[lessons[k]]!.specific == 0 &&
        k + 1 < lessons.length &&
        choices[lessons[k + 1]]!.specific > 0) {
      pick = k + 1;
    }
    final recent = chosen.reversed.take(3).map((e) => e.$2).toSet();
    final names = choices[lessons[pick]]!.names;
    chosen.add((
      lessons[pick],
      names.firstWhere((n) => !recent.contains(n), orElse: () => names.first),
    ));
    k = pick + 2;
  }

  // The lesson being read now always has one.
  final reading = lessons.lastWhere(
    (i) => i <= currentIndex,
    orElse: () => lessons.isEmpty ? -1 : lessons.first,
  );
  if (reading >= 0 && !chosen.any((e) => e.$1 == reading)) {
    final near = {
      for (final (i, name) in chosen)
        if ((i - reading).abs() < 8) name,
    };
    final names = choices[reading]!.names;
    chosen
      ..add((
        reading,
        names.firstWhere((n) => !near.contains(n), orElse: () => names.first),
      ))
      ..sort((a, b) => a.$1.compareTo(b.$1));
  }

  final placed = <PlacedArt>[];
  var before = -1;
  for (final (index, name) in chosen) {
    final from = centres[index].dy - 40;
    final to = index + 1 < centres.length
        ? centres[index + 1].dy + 60
        : centres[index].dy + 60;
    final apart = index == reading || before == reading ? 210.0 : _apart;
    Rect? best;
    var bestCost = double.infinity;
    for (var y = from; y <= to; y += 2) {
      if (placed.isNotEmpty && y - placed.last.rect.center.dy < apart) {
        continue;
      }
      for (final left in [_edge, width - artSize - _edge]) {
        final rect = Rect.fromLTWH(left, y - artSize / 2, artSize, artSize);
        if (rect.top < 0 || taken.any(rect.deflate(6).overlaps)) continue;
        // Prefer the height between the lesson and its practice round, and the
        // other side than last time.
        final sameSide = placed.isNotEmpty && (placed.last.rect.left == left);
        final cost = (y - (from + to) / 2).abs() + (sameSide ? 40 : 0);
        if (cost < bestCost) {
          bestCost = cost;
          best = rect;
        }
      }
    }
    if (best == null) continue;
    before = index;
    placed.add(
      PlacedArt(
        name: name,
        rect: best,
        lesson: nodes[index].id,
        mirrored: (best.left > _edge) != _looksLeft.contains(name),
        awake: currentIndex < 0 || index <= currentIndex + 3,
      ),
    );
  }
  return placed;
}
