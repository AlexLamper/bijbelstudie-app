import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/theme/app_theme.dart';
import 'art_layout.dart';
import 'backdrop_painter.dart';
import 'path_art.dart';

/// A clock for calm movement: seconds since it started, about 30 times a
/// second. Stands still while [running] is off, in a hidden tab, and when the
/// reader asked for less motion.
mixin _CalmClock<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  final time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(_tick);
  double _before = 0;

  double get interval => 1 / 30;

  void _tick(Duration elapsed) {
    final now = _before + elapsed.inMicroseconds / 1e6;
    if (now - time.value >= interval) time.value = now;
  }

  void run(bool on) {
    if (on == _ticker.isActive) return;
    if (on) {
      _before = time.value;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    time.dispose();
    super.dispose();
  }
}

/// One drawing by [name] (a key of `artPainters`), anywhere outside the path.
class ArtPicture extends StatelessWidget {
  const ArtPicture(
    this.name, {
    super.key,
    this.size = artSize,
    this.ground = true,
    this.still = false,
    this.awake = true,
    this.mirrored = false,
  });

  final String name;
  final double size;

  /// The soft patch below the drawing.
  final bool ground;

  /// One frame, for a small mark in a row of text.
  final bool still;

  /// Off: grey and still, for what is yet to come.
  final bool awake;
  final bool mirrored;

  @override
  Widget build(BuildContext context) => PathArtView(
    size: size,
    ground: ground,
    still: still,
    art: PlacedArt(
      name: name,
      rect: Rect.zero,
      lesson: '',
      mirrored: mirrored,
      awake: awake,
    ),
  );
}

/// One drawing beside the path. It only moves while it is on screen.
class PathArtView extends StatefulWidget {
  const PathArtView({
    super.key,
    required this.art,
    this.size = artSize,
    this.ground = true,
    this.still = false,
  });

  final PlacedArt art;
  final double size;
  final bool ground;
  final bool still;

  @override
  State<PathArtView> createState() => _PathArtViewState();
}

class _PathArtViewState extends State<PathArtView>
    with SingleTickerProviderStateMixin, _CalmClock {
  ScrollPosition? _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scroll = Scrollable.maybeOf(context)?.position;
    if (scroll != _scroll) {
      _scroll?.removeListener(_look);
      _scroll = scroll?..addListener(_look);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  @override
  void didUpdateWidget(PathArtView old) {
    super.didUpdateWidget(old);
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  @override
  void dispose() {
    _scroll?.removeListener(_look);
    super.dispose();
  }

  /// Runs the clock only for what the reader can see.
  void _look() {
    if (!mounted) return;
    run(
      widget.art.awake &&
          !widget.still &&
          !MediaQuery.disableAnimationsOf(context) &&
          _onScreen(),
    );
  }

  bool _onScreen() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final top = box.localToGlobal(Offset.zero).dy;
    return top < MediaQuery.sizeOf(context).height && top + box.size.height > 0;
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final art = widget.art;
    Widget picture = CustomPaint(
      size: Size.square(widget.size),
      painter: _ArtPainter(
        name: art.name,
        time: time,
        mirrored: art.mirrored,
        ground: widget.ground ? AppTheme.rule : null,
      ),
    );
    if (!art.awake) {
      picture = Opacity(
        opacity: AppTheme.isDark ? .4 : .5,
        child: ColorFiltered(colorFilter: _grey, child: picture),
      );
    }
    return ExcludeSemantics(
      child: IgnorePointer(child: RepaintBoundary(child: picture)),
    );
  }
}

/// Nearly without colour, for what is still to come.
const _grey = ColorFilter.matrix(<double>[
  .32, .61, .07, 0, 0, //
  .18, .75, .07, 0, 0, //
  .18, .61, .21, 0, 0, //
  0, 0, 0, 1, 0, //
]);

class _ArtPainter extends CustomPainter {
  _ArtPainter({
    required this.name,
    required this.time,
    required this.mirrored,
    required this.ground,
  }) : super(repaint: time);

  final String name;
  final ValueNotifier<double> time;
  final bool mirrored;
  final Color? ground;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);
    if (mirrored) {
      canvas
        ..translate(200, 0)
        ..scale(-1, 1);
    }
    final ground = this.ground;
    if (ground != null) paintArtGround(canvas, ground);
    artPainters[name]?.call(canvas, time.value);
  }

  @override
  bool shouldRepaint(_ArtPainter old) =>
      old.name != name || old.mirrored != mirrored || old.ground != ground;
}

/// What lies at the foot of the path, after the book that is being read.
enum PathMood {
  /// Low green hills.
  leaves,

  /// Sand dunes.
  stars,

  /// Calm water.
  water;

  static PathMood of(String studyTitle) {
    final s = studyTitle.toLowerCase();
    bool has(List<String> words) => words.any(s.contains);
    if (has(const [
      'mark',
      'matt',
      'luk',
      'johannes',
      'jona',
      'noach',
      'handel',
      'mozes',
      'exodus',
      'storm',
    ])) {
      return water;
    }
    if (has(const [
      'genesis',
      'abraham',
      'psalm',
      'job',
      'jesaja',
      'dani',
      'openbaring',
      'david',
      'numeri',
      'deuteron',
      'levit',
      'prediker',
    ])) {
      return stars;
    }
    return leaves;
  }
}

/// The ground behind the path: two low, faint hills at the bottom of the screen
/// and nothing else, so the drawings keep the attention.
class PathBackdrop extends StatefulWidget {
  const PathBackdrop({super.key, required this.mood, required this.scroll});

  final PathMood mood;
  final ScrollController scroll;

  @override
  State<PathBackdrop> createState() => _PathBackdropState();
}

class _PathBackdropState extends State<PathBackdrop>
    with SingleTickerProviderStateMixin, _CalmClock {
  @override
  double get interval => 1 / 20;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    run(!MediaQuery.disableAnimationsOf(context));
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: BackdropPainter(
            mood: widget.mood,
            time: time,
            scroll: widget.scroll,
            dark: AppTheme.isDark,
          ),
        ),
      ),
    );
  }
}
