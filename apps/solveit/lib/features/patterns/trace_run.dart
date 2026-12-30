import '../../domain/lesson.dart';
import '../../domain/trace_script.dart';
import 'dry_run.dart';
import 'pattern_library.dart';

/// Draws a written dry run: one row of values with pointers, and a line that
/// says what is remembered.
DryRun traceRun(TraceScript script) {
  final count = script.row.length;
  final gap = count > 6 ? 5.0 : 12.0;
  final cell = ((DryRun.width - 12 - (count - 1) * gap) / count).clamp(0, 46);
  final hasState = script.steps.any((step) => step.state.isNotEmpty);
  final run = DryRun(hasState ? 214 : 176)
    ..text('goal', script.goal, 170, 12)
    ..cells(
      script.row,
      y: 80,
      w: cell.toDouble(),
      gap: gap,
      size: script.row.any((value) => value.length > 2) && count > 6 ? 12 : 16,
    );
  var shown = <String>{};
  for (final step in script.steps) {
    for (var i = 0; i < count; i++) {
      run.change(
        'n$i',
        tone: step.done.contains(i)
            ? Tone.good
            : step.off.contains(i)
            ? Tone.faded
            : step.pointers.containsValue(i)
            ? Tone.active
            : Tone.plain,
      );
    }
    for (final name in shown.difference(step.pointers.keys.toSet())) {
      run.remove('p$name');
    }
    // Pointers on the same value share the space below it, then above it.
    final used = <int, int>{};
    for (final MapEntry(key: name, value: at) in step.pointers.entries) {
      final turn = used.update(at, (n) => n + 1, ifAbsent: () => 0);
      run.point(
        'p$name',
        name,
        'n$at',
        above: turn == 1,
        gap: turn == 2 ? 88 : 62,
      );
    }
    shown = step.pointers.keys.toSet();
    if (step.state.isEmpty) {
      run.remove('state');
    } else {
      run.text('state', step.state, 170, 196, tone: Tone.plain, size: 14);
    }
    run.step(step.title, step.note);
  }
  return run;
}

/// The animation to offer next to a problem.
class PracticeDryRun {
  const PracticeDryRun({
    required this.title,
    required this.intro,
    required this.build,
    required this.isOwn,
    this.code = '',
  });
  final String title, intro, code;
  final DryRun Function() build;

  /// It runs this problem itself, so it gives the approach away.
  final bool isOwn;
}

PracticeDryRun? dryRunFor(Lesson lesson) {
  if (lesson.trace case final trace?) {
    return PracticeDryRun(
      title: lesson.title,
      intro: lesson.example,
      build: () => traceRun(trace),
      isOwn: true,
    );
  }
  final pattern = patternLessonFor(lesson.pattern);
  return pattern == null
      ? null
      : PracticeDryRun(
          title: pattern.title,
          intro:
              'The same idea on a smaller problem. ${pattern.example} Then try it on yours.',
          build: pattern.dryRun,
          code: pattern.code[CodeLanguage.python]!,
          isOwn: false,
        );
}
