import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../../ui/app_theme.dart';

/// What an item means right now. Colour is never the only signal: the caption
/// always says the same thing in words.
enum Tone { plain, active, solid, good, bad, faded, quiet, ghost }

enum Look { box, round, text, frame, pointUp, pointDown }

/// One thing on the stage. It keeps its [id] from step to step, so the player
/// can move it instead of swapping one picture for another.
@immutable
class Actor {
  const Actor(
    this.id,
    this.label,
    this.x,
    this.y, {
    this.w = 44,
    this.h = 44,
    this.look = Look.box,
    this.tone = Tone.plain,
    this.size = 16,
    this.from,
    this.delay = 0,
  });

  final String id, label;
  final double x, y, w, h, size;
  final Look look;
  final Tone tone;

  /// The item this one flies out of when it first appears.
  final String? from;

  /// How far into the step it appears, from 0 to 1.
  final double delay;

  Actor copyWith({
    String? label,
    double? x,
    double? y,
    double? w,
    Tone? tone,
  }) => Actor(
    id,
    label ?? this.label,
    x ?? this.x,
    y ?? this.y,
    w: w ?? this.w,
    h: h,
    look: look,
    tone: tone ?? this.tone,
    size: size,
    from: from,
    delay: delay,
  );
}

/// A line between two items. It follows them, and can swing to a new target.
@immutable
class Link {
  const Link(
    this.id,
    this.a,
    this.b, {
    this.arrow = false,
    this.tone = Tone.plain,
  });

  final String id, a, b;
  final bool arrow;
  final Tone tone;
}

@immutable
class DryRunStep {
  const DryRunStep({
    required this.title,
    required this.note,
    required this.code,
    required this.actors,
    required this.links,
    required this.exits,
    required this.length,
  });

  final String title, note;

  /// Parts of the Python lines that are running.
  final List<String> code;
  final Map<String, Actor> actors;
  final Map<String, Link> links;

  /// Where items removed in this step fly to.
  final Map<String, String> exits;
  final Duration length;
}

/// Records an algorithm as it runs. Change the stage, then call [step].
class DryRun {
  DryRun(this.height);

  static const width = 340.0;
  final double height;
  final steps = <DryRunStep>[];
  final _actors = <String, Actor>{};
  final _links = <String, Link>{};
  final _exits = <String, String>{};
  var _equations = 0;
  var _parts = 0;

  /// The result box of the latest equation.
  String get result => 'eq$_equations.${_parts - 1}';

  bool uses(Tone tone) => steps.any(
    (step) => step.actors.values.any((actor) => actor.tone == tone),
  );

  Actor actor(String id) => _actors[id]!;
  bool has(String id) => _actors.containsKey(id);

  void put(Actor actor) => _actors[actor.id] = actor;

  void change(
    String id, {
    String? label,
    double? x,
    double? y,
    double? w,
    Tone? tone,
  }) => put(actor(id).copyWith(label: label, x: x, y: y, w: w, tone: tone));

  void paint(Iterable<String> ids, Tone tone) {
    for (final id in ids) {
      change(id, tone: tone);
    }
  }

  void remove(String id, {String? to}) {
    if (_actors.remove(id) != null && to != null) _exits[id] = to;
  }

  void text(
    String id,
    String label,
    double x,
    double y, {
    Tone tone = Tone.quiet,
    double size = 13,
    double delay = 0,
  }) => put(
    Actor(
      id,
      label,
      x,
      y,
      look: Look.text,
      tone: tone,
      size: size,
      delay: delay,
    ),
  );

  void link(Link link) => _links[link.id] = link;
  void unlink(String id) => _links.remove(id);

  /// A centred row of cells named `n0`, `n1`… with small labels `x0`, `x1`…
  void cells(
    List<Object> values, {
    required double y,
    double w = 46,
    double gap = 12,
    double size = 16,
    String Function(int index)? below,
  }) {
    final left = (width - values.length * w - (values.length - 1) * gap) / 2;
    for (final (i, value) in values.indexed) {
      final x = left + w / 2 + i * (w + gap);
      put(Actor('n$i', '$value', x, y, w: w, h: 44, size: size));
      text('x$i', below?.call(i) ?? '$i', x, y + 35, size: 12);
    }
  }

  /// A named pointer above or below an item.
  void point(
    String id,
    String label,
    String target, {
    bool above = false,
    double shift = 0,
    double gap = 58,
  }) {
    final at = actor(target);
    put(
      Actor(
        id,
        label,
        at.x + shift,
        above ? at.y - gap + 12 : at.y + gap,
        w: 40,
        h: 28,
        look: above ? Look.pointDown : Look.pointUp,
        tone: Tone.active,
        size: 13,
      ),
    );
  }

  /// Values named in [from] fly in, then the last part appears as the result.
  void equation(
    List<String> parts, {
    Map<int, String> from = const {},
    required double y,
    double x = width / 2,
  }) {
    clearEquation();
    _equations++;
    _parts = parts.length;
    bool boxed(int i) => from.containsKey(i) || i == parts.length - 1;
    double widthOf(int i) => boxed(i)
        ? math.max(34, 14 + parts[i].length * 9.5)
        : 10 + parts[i].length * 8.0;
    var total = 0.0;
    for (var i = 0; i < parts.length; i++) {
      total += widthOf(i) + 4;
    }
    var left = x - (total - 4) / 2;
    for (final (i, part) in parts.indexed) {
      final w = widthOf(i);
      final last = i == parts.length - 1;
      put(
        Actor(
          'eq$_equations.$i',
          part,
          left + w / 2,
          y,
          w: w,
          h: 34,
          look: boxed(i) ? Look.box : Look.text,
          tone: last
              ? Tone.solid
              : boxed(i)
              ? Tone.active
              : Tone.plain,
          from: from[i],
          delay: last
              ? .55
              : boxed(i)
              ? 0
              : .3,
        ),
      );
      left += w + 4;
    }
  }

  void clearEquation() =>
      _actors.removeWhere((id, _) => id.startsWith('eq$_equations.'));

  void step(
    String title,
    String note, {
    List<String> code = const [],
    int ms = 1000,
  }) {
    steps.add(
      DryRunStep(
        title: title,
        note: note,
        code: code,
        actors: Map.unmodifiable(_actors),
        links: Map.unmodifiable(_links),
        exits: Map.unmodifiable(_exits),
        length: Duration(milliseconds: ms),
      ),
    );
    _exits.clear();
  }
}

/// Plays a [DryRun]. The position is continuous, so 2.5 is halfway between the
/// third and fourth steps, and dragging works like scrubbing a video.
class DryRunPlayer extends ChangeNotifier {
  DryRunPlayer(this.run, TickerProvider vsync)
    : _motion = AnimationController(
        vsync: vsync,
        upperBound: math.max(1, run.steps.length - 1).toDouble(),
      );

  static const speeds = [1.0, 1.5, .6];
  final DryRun run;
  final AnimationController _motion;
  Timer? _hold;
  bool reduceMotion = false;
  bool _playing = false;
  bool _closed = false;
  int _index = 0;
  double _speed = speeds.first;
  bool _guessing = false, _asking = false;
  bool? _lastGuess;
  int _asked = 0, _right = 0;

  /// Stops before each step and asks what comes next. Watching teaches less
  /// than predicting.
  bool get guessing => _guessing;
  bool get asking => _asking;

  /// Whether the guess that led to this step was right.
  bool? get lastGuess => _lastGuess;
  int get asked => _asked;
  int get right => _right;
  late final bool canGuess =
      run.steps.map((step) => step.title).toSet().length >= 4;

  void setGuessing(bool on) {
    _guessing = on;
    _asked = _right = 0;
    _lastGuess = null;
    _asking = false;
    pause();
  }

  /// The next step's title among two others from the same run, near ones first.
  List<String> get choices {
    final answer = run.steps[_index + 1].title;
    final others =
        [
              for (final (i, step) in run.steps.indexed)
                (distance: (i - _index - 1).abs(), title: step.title),
            ]
            .where(
              (item) => item.title != answer && item.title != current.title,
            )
            .toList()
          ..sort((a, b) => a.distance.compareTo(b.distance));
    return [...others.map((item) => item.title).toSet().take(2)]
      ..insert((_index * 2 + answer.length) % 3, answer);
  }

  void guess(String title) {
    if (!_asking) return;
    final correct = title == run.steps[_index + 1].title;
    _asked++;
    if (correct) _right++;
    _jump(_index + 1);
    _lastGuess = correct;
    notifyListeners();
  }

  /// Moves on without a guess.
  void showNext() => _jump(_index + 1);

  Animation<double> get position => _motion;
  int get index => _index;
  int get last => run.steps.length - 1;
  bool get playing => _playing;
  bool get atEnd => _index == last;
  double get speed => _speed;
  DryRunStep get current => run.steps[_index];

  void play() {
    if (_guessing) {
      if (!atEnd) return next();
      _asked = _right = 0;
      return _jump(0);
    }
    if (_playing) return pause();
    if (atEnd) {
      _index = 0;
      _motion.value = 0;
      _playing = true;
      _rest();
    } else {
      _playing = true;
      _forward();
    }
    notifyListeners();
  }

  /// Starts from the beginning, leaving time to read the first step.
  void start() {
    _guessing = _asking = false;
    _index = 0;
    _motion.value = 0;
    _playing = true;
    _rest();
    notifyListeners();
  }

  void pause() {
    _hold?.cancel();
    _playing = false;
    // Finish the move in progress so the picture matches the caption.
    if (_motion.value != _index) unawaited(_go(_index));
    notifyListeners();
  }

  void next() {
    if (!_guessing || _asking || atEnd) return _jump(_index + 1);
    _asking = true;
    _lastGuess = null;
    notifyListeners();
  }

  void back() => _jump(_index - 1);

  void _jump(int target) {
    _asking = false;
    _lastGuess = null;
    _hold?.cancel();
    _playing = false;
    _index = target.clamp(0, last);
    unawaited(_go(_index));
    notifyListeners();
  }

  void scrub(double value) {
    _asking = false;
    _lastGuess = null;
    _hold?.cancel();
    _playing = false;
    _motion.value = value;
    _index = (value - .02).ceil().clamp(0, last);
    notifyListeners();
  }

  void endScrub(double value) => _jump(value.round());

  void changeSpeed() {
    _speed = speeds[(speeds.indexOf(_speed) + 1) % speeds.length];
    notifyListeners();
  }

  void _forward() {
    if (atEnd) {
      _playing = false;
      notifyListeners();
      return;
    }
    _index++;
    notifyListeners();
    unawaited(_go(_index).then((_) => _playing ? _rest() : null));
  }

  void _rest() {
    _hold?.cancel();
    if (_closed) return;
    if (atEnd) {
      _playing = false;
      notifyListeners();
      return;
    }
    // Long enough to read the words before the next move.
    final reading = 700 + (current.title.length + current.note.length) * 36;
    _hold = Timer(Duration(milliseconds: (reading / _speed).round()), _forward);
  }

  Future<void> _go(int target) async {
    if (reduceMotion) {
      _motion.value = target.toDouble();
      return;
    }
    final distance = (target - _motion.value).abs();
    final forward = target > _motion.value;
    final length = run.steps[target].length.inMilliseconds / _speed;
    try {
      await _motion
          .animateTo(
            target.toDouble(),
            duration: Duration(
              milliseconds: forward
                  ? (length * distance.clamp(.2, 1)).round()
                  : 450,
            ),
          )
          .orCancel;
    } on TickerCanceled {
      // Another move took over; it decides what happens next.
      await Completer<void>().future;
    }
  }

  @override
  void dispose() {
    _closed = true;
    _playing = false;
    _hold?.cancel();
    _motion.dispose();
    super.dispose();
  }
}

/// The picture, its caption, and the line of code that is running.
class DryRunView extends StatefulWidget {
  const DryRunView({
    super.key,
    required this.player,
    required this.code,
    this.codeTitle = 'Python line running',
  });
  final DryRunPlayer player;

  /// Leave empty when the run has no code to follow.
  final String code;
  final String codeTitle;

  @override
  State<DryRunView> createState() => _DryRunViewState();
}

class _DryRunViewState extends State<DryRunView> {
  bool _allCode = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.player,
    builder: (context, _) {
      final step = widget.player.current;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _stage(context),
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 104),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _progress(context),
                  const SizedBox(height: 2),
                  if (widget.player.asking)
                    ..._question()
                  else ...[
                    if (widget.player.lastGuess case final right?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          right
                              ? 'Yes, that’s next.'
                              : 'Not this time. Here is what happens:',
                          key: const Key('guess-result'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: right
                                ? context.palette.accent
                                : context.palette.muted,
                          ),
                        ),
                      ),
                    Text(
                      step.title,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      step.note,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (widget.code.isNotEmpty) ...[
            const SizedBox(height: 10),
            // The running line would give the answer away.
            if (!widget.player.asking) _code(context, step),
          ],
        ],
      );
    },
  );

  Widget _progress(BuildContext context) {
    final player = widget.player;
    return Row(
      children: [
        Expanded(
          child: Text(
            player.guessing && player.asked > 0
                ? 'Step ${player.index + 1} of ${player.last + 1} · ${player.right} of ${player.asked} right'
                : 'Step ${player.index + 1} of ${player.last + 1}',
            style: TextStyle(fontSize: 13, color: context.palette.muted),
          ),
        ),
        if (player.canGuess)
          TextButton(
            key: const Key('guess-steps'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: () => player.setGuessing(!player.guessing),
            child: Text(player.guessing ? 'Just watch' : 'Guess each step'),
          ),
      ],
    );
  }

  List<Widget> _question() => [
    const Text(
      'What happens next?',
      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 8),
    for (final choice in widget.player.choices)
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
            onPressed: () => widget.player.guess(choice),
            child: Text(choice),
          ),
        ),
      ),
    TextButton(onPressed: widget.player.showNext, child: const Text('Show me')),
  ];

  Widget _stage(BuildContext context) {
    final run = widget.player.run;
    final colors = StageColors(
      context.palette,
      Theme.of(context).brightness == Brightness.dark,
    );
    return Container(
      key: const Key('dry-run-stage'),
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      decoration: BoxDecoration(
        color: context.palette.recess,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AspectRatio(
                aspectRatio: DryRun.width / run.height,
                // The caption says in words everything the picture shows.
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: DryRunPainter(
                        run,
                        widget.player.position,
                        colors,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 4,
            children: [
              for (final (tone, label) in const [
                (Tone.active, 'Now'),
                (Tone.good, 'Done'),
                (Tone.bad, 'Problem'),
                (Tone.faded, 'Set aside'),
              ])
                if (run.uses(tone)) _key(context, colors, tone, label),
            ],
          ),
        ],
      ),
    );
  }

  Widget _key(
    BuildContext context,
    StageColors colors,
    Tone tone,
    String label,
  ) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Opacity(
        opacity: colors.opacity(tone),
        child: Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            color: colors.fill(tone),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: colors.border(tone), width: 1.5),
          ),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: TextStyle(fontSize: 13, color: context.palette.muted)),
    ],
  );

  Widget _code(BuildContext context, DryRunStep step) {
    final lines = widget.code.split('\n');
    final running = {
      for (final part in step.code)
        lines.indexWhere((line) => line.contains(part)),
    };
    final shown = [
      for (final (index, line) in lines.indexed)
        if (_allCode || running.contains(index)) (index, line),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.codeTitle,
                style: noteLabel.copyWith(color: context.palette.muted),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _allCode = !_allCode),
              child: Text(_allCode ? 'Show less' : 'Show all code'),
            ),
          ],
        ),
        Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(vertical: 8),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: context.palette.recess,
            borderRadius: BorderRadius.circular(12),
          ),
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: box.maxWidth),
                child: IntrinsicWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            'No code runs in this step',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.7,
                              color: context.palette.muted,
                            ),
                          ),
                        ),
                      for (final (index, line) in shown)
                        Container(
                          color: running.contains(index)
                              ? context.palette.accentWash
                              : null,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            _allCode ? line : line.trim(),
                            softWrap: false,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 14,
                              height: 1.7,
                              color: _allCode && !running.contains(index)
                                  ? context.palette.muted
                                  : context.palette.ink,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DryRunControls extends StatelessWidget {
  const DryRunControls({super.key, required this.player});
  final DryRunPlayer player;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: player.position,
          builder: (context, _) => SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
              inactiveTrackColor: context.palette.line,
            ),
            child: Slider(
              max: player.last.toDouble(),
              value: player.position.value.clamp(0, player.last.toDouble()),
              onChanged: player.scrub,
              onChangeEnd: player.endScrub,
              semanticFormatterCallback: (value) =>
                  'Step ${value.round() + 1} of ${player.last + 1}',
            ),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Balances the speed button so Play stays in the middle.
              const SizedBox(width: 60),
              IconButton(
                tooltip: 'Previous step',
                iconSize: 28,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: player.index == 0 ? null : player.back,
                icon: const Icon(Icons.skip_previous),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: player.play,
                icon: Icon(
                  player.guessing && !player.atEnd
                      ? Icons.arrow_forward
                      : player.playing
                      ? Icons.pause
                      : player.atEnd
                      ? Icons.replay
                      : Icons.play_arrow,
                  size: 22,
                ),
                label: Text(
                  player.guessing && !player.atEnd
                      ? 'Next'
                      : player.playing
                      ? 'Pause'
                      : player.atEnd
                      ? 'Replay'
                      : 'Play',
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Next step',
                iconSize: 28,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: player.atEnd ? null : player.next,
                icon: const Icon(Icons.skip_next),
              ),
              SizedBox(
                width: 60,
                child: Tooltip(
                  message: 'Change speed',
                  child: TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: player.changeSpeed,
                    child: Text(
                      '${player.speed == 1 ? '1' : player.speed}×',
                      semanticsLabel: 'Speed ${player.speed} times',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

@immutable
class StageColors {
  const StageColors(this.palette, this.dark);
  final StudyPalette palette;
  final bool dark;

  Color get _good => dark ? const Color(0xFF6FD3A0) : const Color(0xFF1A7F4E);
  Color get _goodWash =>
      dark ? const Color(0xFF16382A) : const Color(0xFFDDF3E7);
  Color get _bad => dark ? const Color(0xFFFF9C91) : const Color(0xFFB3261E);
  Color get _badWash =>
      dark ? const Color(0xFF46211F) : const Color(0xFFFBE5E2);

  Color fill(Tone tone) => switch (tone) {
    Tone.active => palette.accentWash,
    Tone.solid => palette.accent,
    Tone.good => _goodWash,
    Tone.bad => _badWash,
    Tone.ghost => palette.sheet.withValues(alpha: 0),
    _ => palette.sheet,
  };

  Color border(Tone tone) => switch (tone) {
    Tone.active || Tone.solid => palette.accent,
    Tone.good => _good,
    Tone.bad => _bad,
    Tone.ghost => palette.line.withValues(alpha: 0),
    Tone.faded => palette.muted,
    _ => dark ? const Color(0xFF46546B) : const Color(0xFFC3CCDA),
  };

  Color label(Tone tone) => switch (tone) {
    Tone.solid => palette.onAccent,
    Tone.quiet => palette.muted,
    _ => palette.ink,
  };

  /// Text and pointers have no box, so the letters carry the colour.
  Color ink(Tone tone) => switch (tone) {
    Tone.active || Tone.solid => palette.accent,
    Tone.good => _good,
    Tone.bad => _bad,
    Tone.quiet => palette.muted,
    _ => palette.ink,
  };

  double opacity(Tone tone) => tone == Tone.faded ? .38 : 1;

  @override
  bool operator ==(Object other) =>
      other is StageColors && other.palette == palette && other.dark == dark;

  @override
  int get hashCode => Object.hash(palette, dark);
}

/// An item partway through a step.
class _Drawn {
  _Drawn(
    this.actor,
    this.center,
    this.w,
    this.h,
    this.fill,
    this.border,
    this.ink,
    this.opacity, {
    required this.line,
    required this.weight,
    this.zoom = 1,
    this.flying = false,
  });

  final Actor actor;
  final Offset center;
  final double w, h, opacity, zoom, line;
  final FontWeight weight;
  final Color fill, border, ink;
  final bool flying;
}

double _lineOf(Tone tone) => switch (tone) {
  Tone.plain || Tone.faded => 1.2,
  _ => 2,
};

FontWeight _weightOf(Tone tone) =>
    tone == Tone.quiet ? FontWeight.w500 : FontWeight.w700;

double _part(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

double _mix(double a, double b, double t) => a + (b - a) * t;

class DryRunPainter extends CustomPainter {
  DryRunPainter(this.run, this.position, this._colors)
    : super(repaint: position);

  final DryRun run;
  final Animation<double> position;
  final StageColors _colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / DryRun.width);
    final last = run.steps.length - 1;
    final at = position.value.clamp(0.0, last.toDouble());
    final before = at.floor();
    final after = math.min(before + 1, last);
    paintBetween(canvas, run.steps[before], run.steps[after], at - before);
  }

  void paintBetween(Canvas canvas, DryRunStep a, DryRunStep b, double t) {
    final drawn = <String, _Drawn>{};
    for (final actor in a.actors.values) {
      final next = b.actors[actor.id];
      drawn[actor.id] = next == null
          ? _leaving(actor, b.actors[b.exits[actor.id]], t)
          : _moving(actor, next, t);
    }
    for (final actor in b.actors.values) {
      if (a.actors.containsKey(actor.id)) continue;
      final source = a.actors[actor.from] ?? b.actors[actor.from];
      drawn[actor.id] = _entering(actor, source, t);
    }
    // Frames sit behind what they surround; flying items pass over everything.
    bool isFrame(_Drawn item) => item.actor.look == Look.frame && !item.flying;
    drawn.values.where(isFrame).forEach((item) => _paintActor(canvas, item));
    for (final id in {...a.links.keys, ...b.links.keys}) {
      _paintLink(canvas, a.links[id], b.links[id], drawn, t);
    }
    for (final flying in [false, true]) {
      drawn.values
          .where((item) => item.flying == flying && !isFrame(item))
          .forEach((item) => _paintActor(canvas, item));
    }
  }

  Color _inkOf(Actor actor) => switch (actor.look) {
    Look.text ||
    Look.frame ||
    Look.pointUp ||
    Look.pointDown => _colors.ink(actor.tone),
    _ => _colors.label(actor.tone),
  };

  _Drawn _moving(Actor a, Actor b, double t) {
    final move = Curves.easeInOutCubic.transform(_part(t, 0, .8));
    final relabelled = a.label != b.label;
    // New words and their colour change together.
    final tint = relabelled
        ? _part(t, .6, .8)
        : Curves.easeOut.transform(_part(t, .1, .7));
    final pop = relabelled ? math.sin(_part(t, .55, 1) * math.pi) * .18 : 0.0;
    return _Drawn(
      relabelled && t < .7 ? a : b,
      _bow(Offset(a.x, a.y), Offset(b.x, b.y), move),
      _mix(a.w, b.w, move),
      _mix(a.h, b.h, move),
      Color.lerp(_colors.fill(a.tone), _colors.fill(b.tone), tint)!,
      Color.lerp(_colors.border(a.tone), _colors.border(b.tone), tint)!,
      Color.lerp(_inkOf(a), _inkOf(b), tint)!,
      _mix(_colors.opacity(a.tone), _colors.opacity(b.tone), tint),
      line: _mix(_lineOf(a.tone), _lineOf(b.tone), tint),
      weight: _weightOf(t < (relabelled ? .7 : .4) ? a.tone : b.tone),
      zoom: 1 + pop,
    );
  }

  _Drawn _entering(Actor actor, Actor? source, double t) {
    final local = _part(t, actor.delay, 1);
    final move = Curves.easeInOutCubic.transform(local);
    var center = Offset(actor.x, actor.y);
    if (source != null) {
      center = _arc(Offset(source.x, source.y), center, move);
    }
    return _Drawn(
      actor,
      center,
      source == null ? actor.w : _mix(source.w, actor.w, move),
      source == null ? actor.h : _mix(source.h, actor.h, move),
      _colors.fill(actor.tone),
      _colors.border(actor.tone),
      _inkOf(actor),
      _colors.opacity(actor.tone) *
          (source == null ? _part(local, .1, .7) : _part(local, 0, .12)),
      line: _lineOf(actor.tone),
      weight: _weightOf(actor.tone),
      zoom: source == null ? _mix(.8, 1, Curves.easeOut.transform(local)) : 1,
      flying: source != null && t < 1,
    );
  }

  _Drawn _leaving(Actor actor, Actor? target, double t) {
    final move = Curves.easeInOutCubic.transform(_part(t, 0, .85));
    final from = Offset(actor.x, actor.y);
    // Landing on plain text, it keeps its size so its own words still fit.
    final shape = target?.look == Look.text ? null : target;
    return _Drawn(
      actor,
      target == null ? from : _arc(from, Offset(target.x, target.y), move),
      shape == null ? actor.w : _mix(actor.w, shape.w, move),
      shape == null ? actor.h : _mix(actor.h, shape.h, move),
      _colors.fill(actor.tone),
      _colors.border(actor.tone),
      _inkOf(actor),
      _colors.opacity(actor.tone) *
          (1 - (target == null ? _part(t, 0, .35) : _part(t, .7, .9))),
      line: _lineOf(actor.tone),
      weight: _weightOf(actor.tone),
      flying: target != null && t > 0,
    );
  }

  /// Diagonal moves curve to their own right, so two items that swap places
  /// pass around each other. Straight slides stay straight.
  Offset _bow(Offset from, Offset to, double t) {
    final at = Offset.lerp(from, to, t)!;
    final way = to - from;
    if (way.dx.abs() < 1 || way.dy.abs() < 1) return at;
    final side = Offset(-way.dy, way.dx) / way.distance;
    final width = math.min(26, way.distance * .2);
    return at + side * (math.sin(t * math.pi) * width);
  }

  Offset _arc(Offset from, Offset to, double t) {
    final lift = math.min(26, (to - from).distance * .16);
    return Offset.lerp(from, to, t)! - Offset(0, math.sin(t * math.pi) * lift);
  }

  void _paintActor(Canvas canvas, _Drawn item) {
    if (item.opacity <= 0) return;
    final actor = item.actor;
    final rect = Rect.fromCenter(
      center: item.center,
      width: item.w * item.zoom,
      height: item.h * item.zoom,
    );
    Paint fill(Color color) =>
        Paint()..color = color.withValues(alpha: color.a * item.opacity);
    Paint stroke(Color color, double width) => fill(color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;

    switch (actor.look) {
      case Look.box || Look.round:
        final radius = actor.look == Look.round
            ? rect.shortestSide / 2
            : math.min(9.0, rect.height * .25);
        final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
        canvas.drawRRect(shape, fill(item.fill));
        canvas.drawRRect(shape, stroke(item.border, item.line));
        _paintLabel(canvas, item, item.center);
      case Look.frame:
        final shape = RRect.fromRectAndRadius(rect, const Radius.circular(13));
        canvas.drawRRect(shape, fill(item.fill.withValues(alpha: .55)));
        canvas.drawRRect(shape, stroke(item.border, 2));
      case Look.text:
        _paintLabel(canvas, item, item.center);
      case Look.pointUp || Look.pointDown:
        final way = actor.look == Look.pointUp ? -1.0 : 1.0;
        final tip = item.center + Offset(0, way * 15);
        canvas.drawPath(
          Path()
            ..moveTo(tip.dx, tip.dy)
            ..lineTo(tip.dx - 6, tip.dy - way * 9)
            ..lineTo(tip.dx + 6, tip.dy - way * 9)
            ..close(),
          fill(item.ink),
        );
        _paintLabel(canvas, item, item.center - Offset(0, way * 3));
    }
  }

  void _paintLabel(Canvas canvas, _Drawn item, Offset center) {
    if (item.actor.label.isEmpty) return;
    final painter = TextPainter(
      text: TextSpan(
        text: item.actor.label,
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: item.actor.size * item.zoom,
          fontWeight: item.weight,
          color: item.ink.withValues(alpha: item.opacity),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
    painter.dispose();
  }

  void _paintLink(
    Canvas canvas,
    Link? a,
    Link? b,
    Map<String, _Drawn> drawn,
    double t,
  ) {
    final link = b ?? a!;
    final start = drawn[link.a];
    var end = drawn[link.b];
    if (start == null || end == null) return;
    var target = end.center;
    if (a != null && b != null && a.b != b.b) {
      // Swing the arrow over the top to its new target.
      final old = drawn[a.b];
      if (old != null) {
        final move = Curves.easeInOutCubic.transform(_part(t, .1, .9));
        // A line that already hangs down has nothing to swing over.
        final level = (start.center.dy - end.center.dy).abs() < 40;
        target =
            Offset.lerp(old.center, end.center, move)! -
            Offset(0, level ? math.sin(move * math.pi) * 62 : 0);
        if (move < .5) end = old;
      }
    }
    final from = _edge(start, target, 2);
    final to = _edge(
      _Drawn(
        end.actor,
        target,
        end.w,
        end.h,
        end.fill,
        end.border,
        end.ink,
        end.opacity,
        line: end.line,
        weight: end.weight,
      ),
      start.center,
      link.arrow ? 5 : 2,
    );
    final tone = Color.lerp(
      _colors.border((a ?? b)!.tone),
      _colors.border(link.tone),
      _part(t, .1, .7),
    )!;
    final opacity =
        (b == null ? 1 - _part(t, 0, .5) : 1.0) * _colors.opacity(link.tone);
    final paint = Paint()
      ..color = tone.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = _mix(
        (a ?? link).tone == Tone.plain ? 2 : 3,
        link.tone == Tone.plain ? 2 : 3,
        _part(t, .1, .7),
      )
      ..strokeCap = StrokeCap.round;
    var path = Path()
      ..moveTo(from.dx, from.dy)
      ..lineTo(to.dx, to.dy);
    final grow = a == null ? Curves.easeInOut.transform(_part(t, 0, .7)) : 1.0;
    var tip = to;
    if (grow < 1) {
      final PathMetric? metric = path.computeMetrics().firstOrNull;
      if (metric == null || grow == 0) return;
      path = metric.extractPath(0, metric.length * grow);
      tip = Offset.lerp(from, to, grow)!;
    }
    canvas.drawPath(path, paint);
    if (link.arrow && (to - from).distance > 4) {
      final angle = (to - from).direction;
      canvas.drawPath(
        Path()
          ..moveTo(
            tip.dx + math.cos(angle + 2.6) * 10,
            tip.dy + math.sin(angle + 2.6) * 10,
          )
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(
            tip.dx + math.cos(angle - 2.6) * 10,
            tip.dy + math.sin(angle - 2.6) * 10,
          ),
        paint,
      );
    }
  }

  /// Where a line from this item's centre towards [other] leaves its outline.
  Offset _edge(_Drawn item, Offset other, double gap) {
    final way = other - item.center;
    if (way.distance < 1) return item.center;
    final unit = way / way.distance;
    final reach = item.actor.look == Look.round
        ? math.min(item.w, item.h) / 2
        : math.min(
            unit.dx == 0 ? double.infinity : item.w / 2 / unit.dx.abs(),
            unit.dy == 0 ? double.infinity : item.h / 2 / unit.dy.abs(),
          );
    return item.center + unit * math.min(reach + gap, way.distance / 2);
  }

  @override
  bool shouldRepaint(DryRunPainter old) =>
      old.run != run || old.position != position || old._colors != _colors;
}
