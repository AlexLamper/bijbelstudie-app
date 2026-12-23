import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/pressable.dart';
import '../../learn/present/answer_feedback.dart';
import '../../learn/present/learn_ui.dart';
import '../data/leerpad_data.dart';
import '../domain/leerpad_models.dart';

const _sea = Color(0xFFBFDCE3);
const _land = Color(0xFFF1ECDD);
const _coast = Color(0xFF93BAC4);

/// The drawn land itself: sea, coast, lakes, rivers and their names.
class LeerpadLand extends ConsumerWidget {
  const LeerpadLand({super.key, this.avoid = const []});

  /// Places with a label of their own: a region name next to one is left out.
  final List<BiblePlace> avoid;

  static const _names = <(String, double, double)>[
    ('Middellandse Zee', 32.55, 34.35),
    ('Dode Zee', 31.45, 35.49),
    ('GALILEA', 32.92, 35.32),
    ('SAMARIA', 32.2, 35.2),
    ('JUDEA', 31.55, 34.98),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final map = ref.watch(baseMapProvider).value;
    if (map == null) return const SizedBox.shrink();
    return Stack(
      children: [
        PolygonLayer(
          simplificationTolerance: 0.2,
          polygons: [
            for (final p in map.land)
              Polygon(
                points: p,
                color: _land,
                borderColor: _coast,
                borderStrokeWidth: 1.5,
              ),
          ],
        ),
        PolylineLayer(
          simplificationTolerance: 0.2,
          polylines: [
            for (final p in map.rivers)
              Polyline(
                points: p,
                color: const Color(0xFF7FB4C2),
                strokeWidth: 2.2,
              ),
          ],
        ),
        PolygonLayer(
          simplificationTolerance: 0.2,
          polygons: [
            for (final p in map.water)
              Polygon(
                points: p,
                color: _sea,
                borderColor: _coast,
                borderStrokeWidth: 1.5,
              ),
          ],
        ),
        MarkerLayer(
          markers: [
            for (final (name, lat, lon) in _names)
              if (!avoid.any(
                (p) =>
                    (p.point.latitude - lat).abs() < 0.4 &&
                    (p.point.longitude - lon).abs() < 0.6,
              ))
                Marker(
                  point: LatLng(lat, lon),
                  width: 130,
                  height: 18,
                  child: IgnorePointer(
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: AppTheme.sansFontName,
                        fontSize: 10.5,
                        letterSpacing: name == name.toUpperCase() ? 2 : 0.3,
                        fontStyle: name == name.toUpperCase()
                            ? FontStyle.normal
                            : FontStyle.italic,
                        fontWeight: FontWeight.w600,
                        color: name == name.toUpperCase()
                            ? const Color(0xFFA79C7C)
                            : const Color(0xFF4F8593),
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ],
    );
  }
}

/// The credit the place data asks for, small but always there.
class MapCredit extends StatelessWidget {
  const MapCredit({super.key});

  @override
  Widget build(BuildContext context) => const Align(
    alignment: Alignment.bottomRight,
    child: Padding(
      padding: EdgeInsets.fromLTRB(0, 0, 10, 5),
      child: Text(
        'OpenBible.info (CC BY) · Natural Earth',
        style: TextStyle(fontSize: 9, color: Color(0xFF6B7280)),
      ),
    ),
  );
}

enum PinTone { idle, active, right, wrong }

/// A place label with its dot exactly on the coordinate.
Marker placeMarker(
  BiblePlace place, {
  required PinTone tone,
  required bool below,
  VoidCallback? onTap,
}) {
  final color = switch (tone) {
    PinTone.idle => const Color(0xFF0F766E),
    PinTone.active => const Color(0xFF0F766E),
    PinTone.right => AppTheme.positive,
    PinTone.wrong => AppTheme.destructive,
  };
  final filled = tone != PinTone.idle;
  final label = Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: filled ? color : Colors.white,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: color, width: 1.5),
      boxShadow: const [
        BoxShadow(
          color: Color(0x29111827),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Text(
      place.name,
      maxLines: 1,
      style: TextStyle(
        fontFamily: AppTheme.sansFontName,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: filled ? Colors.white : color,
      ),
    ),
  );
  final dot = Container(
    width: 14,
    height: 14,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2.5),
    ),
  );
  return Marker(
    point: place.point,
    width: 150,
    height: 80,
    child: GestureDetector(
      behavior: HitTestBehavior.deferToChild,
      onTap: onTap,
      child: Stack(
        alignment: Alignment.center,
        children: [
          dot,
          Align(
            alignment: below ? Alignment.bottomCenter : Alignment.topCenter,
            child: label,
          ),
        ],
      ),
    ),
  );
}

/// Which labels hang under their dot: of two places close together the
/// southern one, so the names never cover each other.
Set<String> labelsBelow(List<BiblePlace> places) {
  final below = <String>{};
  for (final a in places) {
    for (final b in places) {
      if (identical(a, b)) continue;
      final near =
          (a.point.latitude - b.point.latitude).abs() < 0.7 &&
          (a.point.longitude - b.point.longitude).abs() < 0.8;
      if (near && a.point.latitude < b.point.latitude) below.add(a.name);
    }
  }
  return below;
}

/// "Waar gebeurde het?": find the places of the story on the real map.
class MapStepView extends ConsumerStatefulWidget {
  const MapStepView({
    super.key,
    required this.step,
    required this.book,
    required this.chapter,
    required this.onDone,
  });

  /// Where the lesson is: a name can belong to several places.
  final String book;
  final int chapter;

  final MapStep step;

  /// Called once every task is solved (at once when there are none).
  final VoidCallback onDone;

  @override
  ConsumerState<MapStepView> createState() => _MapStepViewState();
}

class _MapStepViewState extends ConsumerState<MapStepView> {
  int _task = 0;
  String? _tapped;
  bool _solved = false;

  List<MapTask> get _tasks => widget.step.tasks;
  bool get _finished => _task >= _tasks.length;

  @override
  void initState() {
    super.initState();
    if (_tasks.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone());
    }
  }

  void _tap(BiblePlace place) {
    if (_solved) return;
    if (_finished) {
      AppHaptics.selection();
      setState(() => _tapped = place.name);
      return;
    }
    final right = place.name == _tasks[_task].place;
    answerFeel(right);
    setState(() {
      _tapped = place.name;
      _solved = right;
    });
    if (right && _task == _tasks.length - 1) widget.onDone();
  }

  void _nextTask() => setState(() {
    _task++;
    _tapped = null;
    _solved = false;
  });

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final index = ref.watch(placesIndexProvider).value;
    final step = widget.step;
    if (index == null) return const SizedBox(height: 380);
    final places = [
      for (final name in {
        ...step.focus,
        for (final t in step.tasks) t.place,
        ...step.also,
      })
        ?index.byName(name, book: widget.book, chapter: widget.chapter),
    ];
    if (places.isEmpty) return const SizedBox.shrink();
    final below = labelsBelow(places);
    final points = [for (final p in places) p.point];
    final task = _finished ? null : _tasks[_task];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_tasks.length > 1) ...[
          LearnEyebrow('Plaats ${_task + 1} van ${_tasks.length}'),
          const SizedBox(height: 6),
        ],
        Text(
          task?.q ?? step.title,
          style: AppTheme.screenTitle.copyWith(fontSize: 22, height: 1.25),
        ),
        const SizedBox(height: 14),
        Container(
          height: 360,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: _sea,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.rule),
          ),
          child: FlutterMap(
            options: MapOptions(
              backgroundColor: _sea,
              backgroundGridOptions: null,
              initialCenter: points.first,
              initialZoom: 9,
              initialCameraFit: points.length > 1
                  ? CameraFit.coordinates(
                      coordinates: points,
                      padding: const EdgeInsets.fromLTRB(64, 56, 64, 56),
                      maxZoom: 9.6,
                    )
                  : null,
              interactionOptions: const InteractionOptions(
                flags:
                    InteractiveFlag.drag |
                    InteractiveFlag.pinchZoom |
                    InteractiveFlag.doubleTapZoom,
              ),
            ),
            children: [
              LeerpadLand(avoid: places),
              MarkerLayer(
                markers: [
                  for (final p in places)
                    placeMarker(
                      p,
                      below: below.contains(p.name),
                      tone: _tapped != p.name
                          ? PinTone.idle
                          : task == null
                          ? PinTone.active
                          : (_solved ? PinTone.right : PinTone.wrong),
                      onTap: () => _tap(p),
                    ),
                ],
              ),
              const MapCredit(),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _message(task),
        ),
        if (_solved && _task < _tasks.length - 1) ...[
          const SizedBox(height: 12),
          LearnButton(
            label: 'Volgende plaats',
            kind: LearnBtnKind.secondary,
            onPressed: _nextTask,
          ),
        ],
      ],
    );
  }

  Widget _message(MapTask? task) {
    final tapped = _tapped;
    if (tapped == null) {
      return Text(
        'Tik op een plaats op de kaart.',
        key: const ValueKey('hint'),
        style: AppTheme.bodyMuted,
      );
    }
    final note = widget.step.notes[tapped];
    final (icon, color, text) = _solved
        ? (Icons.check_rounded, AppTheme.positive, task!.exp)
        : task == null
        ? (Icons.place_outlined, AppTheme.tealStrong, note ?? tapped)
        : (
            Icons.place_outlined,
            AppTheme.tealStrong,
            'Dit is $tapped. Probeer nog eens een andere plaats.',
          );
    return LearnCard(
      key: ValueKey('$tapped-$_solved'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: AppTheme.bodyLead.copyWith(fontSize: 15)),
          ),
        ],
      ),
    );
  }
}

/// The strip on top of the story: the map travels along to where the scene
/// plays, with the way already walked drawn behind it.
class JourneyMap extends ConsumerStatefulWidget {
  const JourneyMap({
    super.key,
    required this.walked,
    this.others = const [],
    required this.book,
    required this.chapter,
  });

  /// Where the lesson is: a name can belong to several places.
  final String book;
  final int chapter;

  /// Place names in the order the story reached them; the last is "here".
  final List<String> walked;

  /// Places the scene only mentions. With these the map shows them all at once
  /// and draws no road.
  final List<String> others;

  @override
  ConsumerState<JourneyMap> createState() => _JourneyMapState();
}

class _JourneyMapState extends ConsumerState<JourneyMap>
    with SingleTickerProviderStateMixin {
  final _map = MapController();
  late final _travel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  LatLng? _from;
  LatLng? _to;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _travel.addListener(() {
      final from = _from, to = _to;
      if (!_ready || from == null || to == null) return;
      final t = Curves.easeInOutCubic.transform(_travel.value);
      _map.move(
        LatLng(
          from.latitude + (to.latitude - from.latitude) * t,
          from.longitude + (to.longitude - from.longitude) * t,
        ),
        // Up a little on the way, so the distance is felt.
        8.7 - 0.9 * (1 - (2 * t - 1).abs()),
      );
    });
  }

  @override
  void dispose() {
    _travel.dispose();
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final index = ref.watch(placesIndexProvider).value;
    BiblePlace? find(String name) =>
        index?.byName(name, book: widget.book, chapter: widget.chapter);
    final places = [for (final n in widget.walked) ?find(n)];
    if (places.isEmpty) {
      return const ColoredBox(color: _sea);
    }
    final here = places.last;
    final others = [for (final n in widget.others) ?find(n)];
    final overview = others.isNotEmpty;
    // A scene has its own map: it opens where the story came from and then
    // travels to where it is now.
    if (_to == null) {
      _to = here.point;
      _from = overview || MediaQuery.disableAnimationsOf(context)
          ? null
          : places.where((p) => p.point != here.point).lastOrNull?.point;
    }
    final distinct = {
      for (final p in [
        ...(overview ? [here] : places),
        ...others,
      ])
        p.name: p,
    }.values.toList();
    final below = labelsBelow(distinct);
    return IgnorePointer(
      child: FlutterMap(
        mapController: _map,
        options: MapOptions(
          backgroundColor: _sea,
          backgroundGridOptions: null,
          initialCenter: _from ?? here.point,
          initialZoom: 8.7,
          initialCameraFit: overview
              ? CameraFit.coordinates(
                  coordinates: [for (final p in distinct) p.point],
                  padding: const EdgeInsets.fromLTRB(60, 40, 60, 40),
                )
              : null,
          onMapReady: () {
            _ready = true;
            if (_from != null) _travel.forward(from: 0);
          },
        ),
        children: [
          LeerpadLand(avoid: distinct),
          if (places.length > 1 && !overview)
            PolylineLayer(
              polylines: [
                Polyline(
                  points: [for (final p in places) p.point],
                  strokeWidth: 3,
                  color: const Color(0xFF0F766E),
                  pattern: const StrokePattern.dotted(spacingFactor: 2.2),
                ),
              ],
            ),
          MarkerLayer(
            markers: [
              for (final p in distinct)
                placeMarker(
                  p,
                  below: below.contains(p.name),
                  tone: p.name == here.name ? PinTone.active : PinTone.idle,
                ),
            ],
          ),
          const MapCredit(),
        ],
      ),
    );
  }
}
