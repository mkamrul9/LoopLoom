/// One moment of a written dry run.
class TraceStep {
  const TraceStep({
    required this.title,
    required this.note,
    this.pointers = const {},
    this.done = const {},
    this.off = const {},
    this.state = '',
  });
  final String title, note, state;

  /// Pointer name to position in the row.
  final Map<String, int> pointers;
  final Set<int> done, off;
}

/// A dry run written as plain text, so a new problem can have its own
/// animation without anyone writing Dart.
///
/// ```text
/// goal: Find two numbers that add to 9
/// row: 2, 7, 11
/// Look at 2 | Its partner is 7. Not seen yet. | i=0 | seen: 2
/// Look at 7 | 2 is already saved. | i=1 done=0,1 | Return [0, 1]
/// ```
class TraceScript {
  const TraceScript({
    required this.goal,
    required this.row,
    required this.steps,
  });
  final String goal;
  final List<String> row;
  final List<TraceStep> steps;

  static const maxCells = 10, maxSteps = 30;
  static final _name = RegExp(r'^[A-Za-z][A-Za-z0-9]{0,5}$');

  /// Reads the text and says, by line, what needs fixing. Empty text is fine
  /// and means there is no dry run.
  static ({TraceScript? script, List<String> problems}) read(String text) {
    final problems = <String>[];
    var goal = '';
    var row = const <String>[];
    final steps = <TraceStep>[];
    if (text.trim().isEmpty) return (script: null, problems: problems);
    for (final (index, raw) in text.split('\n').indexed) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      void problem(String what) => problems.add('Line ${index + 1}: $what');
      final lower = line.toLowerCase();
      if (lower.startsWith('goal:')) {
        goal = line.substring(5).trim();
        if (goal.length > 48) problem('keep the goal under 48 characters.');
        continue;
      }
      if (lower.startsWith('row:')) {
        row = [
          for (final cell in line.substring(4).split(','))
            if (cell.trim().isNotEmpty) cell.trim(),
        ];
        if (row.isEmpty) problem('add the values after “row:”.');
        if (row.length > maxCells) problem('use at most $maxCells values.');
        if (row.any((cell) => cell.length > 4)) {
          problem('keep each value to 4 characters.');
        }
        continue;
      }
      if (row.isEmpty) {
        problem('put “row: …” before the first step.');
        break;
      }
      final parts = [for (final part in line.split('|')) part.trim()];
      if (parts.length < 2 || parts[0].isEmpty || parts[1].isEmpty) {
        problem('write a title, then |, then what happens.');
        continue;
      }
      if (parts.length > 4) problem('use at most four parts split by |.');
      if (parts[0].length > 60) problem('keep the title under 60 characters.');
      if (parts[1].length > 240) problem('keep the note under 240 characters.');
      final pointers = <String, int>{};
      final done = <int>{}, off = <int>{};
      for (final mark in (parts.length > 2 ? parts[2] : '').split(
        RegExp(r'\s+'),
      )) {
        if (mark.isEmpty) continue;
        final split = mark.split('=');
        final spots = [
          if (split.length == 2)
            for (final spot in split[1].split(',')) int.tryParse(spot),
        ];
        if (!_name.hasMatch(split.first) ||
            spots.isEmpty ||
            spots.any((at) => at == null || at < 0 || at >= row.length)) {
          problem(
            '“$mark” should look like i=0 or done=0,1, using positions 0 to ${row.length - 1}.',
          );
          continue;
        }
        switch (split.first) {
          case 'done':
            done.addAll(spots.cast<int>());
          case 'off':
            off.addAll(spots.cast<int>());
          case final name when spots.length == 1:
            pointers[name] = spots.first!;
          default:
            problem('a pointer can only be in one place: “$mark”.');
        }
      }
      if (pointers.length > 3) problem('use at most three pointers.');
      final state = parts.length > 3 ? parts[3] : '';
      if (state.length > 48) problem('keep the state under 48 characters.');
      steps.add(
        TraceStep(
          title: parts[0],
          note: parts[1],
          pointers: pointers,
          done: done,
          off: off,
          state: state,
        ),
      );
    }
    if (problems.isEmpty && steps.length < 2) {
      problems.add('Write at least two steps.');
    }
    if (steps.length > maxSteps) problems.add('Use at most $maxSteps steps.');
    return (
      script: problems.isEmpty
          ? TraceScript(goal: goal, row: row, steps: steps)
          : null,
      problems: problems,
    );
  }
}
