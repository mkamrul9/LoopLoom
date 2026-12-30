import 'dart:convert';

import '../domain/lesson.dart';
import '../domain/trace_script.dart';
import 'blind75_curriculum.dart';
import 'lesson_catalog.dart';
import 'mastery300_curriculum.dart';
import 'practice_paths.dart';

/// Pattern names offered for new problems. They match the pattern lessons, so
/// a new problem gets the right animation and coach questions.
const catalogPatterns = <String>[
  'Arrays & hashing',
  'Two pointers',
  'Sliding window',
  'Binary search',
  'Linked lists',
  'Stacks',
  'Trees',
  'Tries',
  'Backtracking',
  'Heaps',
  'Graphs',
  'Advanced graphs',
  '1-D dynamic programming',
  '2-D dynamic programming',
  'Greedy',
  'Intervals',
  'Bit manipulation',
  'Math & geometry',
];

const catalogDifficulties = ['Easy', 'Medium', 'Hard'];

/// Names for things that can be hidden. A key is `kind:id`.
abstract final class CatalogKey {
  static const patterns = 'section:patterns', courses = 'section:courses';
  static const check = 'section:check';
  static String course(String id) => 'course:$id';
  static const lab = 'course:lab';
  static String path(int index) => 'path:$index';
  static String pattern(String title) => 'pattern:$title';
  static String problem(String lessonId) => 'problem:$lessonId';
}

/// A problem written or edited in the admin panel.
class CatalogProblem {
  const CatalogProblem({
    required this.id,
    this.title = '',
    this.pattern = 'Arrays & hashing',
    this.difficulty = 'Easy',
    this.summary = '',
    this.statement = '',
    this.example = '',
    this.constraints = '',
    this.edgeCases = const [],
    this.hints = const [],
    this.explanation = '',
    this.questions = const [],
    this.checks = const [],
    this.arguments = const [],
    this.result = BlindValueKind.integer,
    this.trace = '',
    this.sourceUrl = '',
  });

  /// Starts from a problem that ships with the app, to edit its text.
  factory CatalogProblem.from(Lesson lesson, {String difficulty = 'Medium'}) =>
      CatalogProblem(
        id: lesson.id,
        title: lesson.title,
        pattern: lesson.pattern,
        difficulty: difficulty,
        summary: lesson.summary,
        statement: lesson.statement,
        example: lesson.example,
        constraints: lesson.constraints,
        hints: lesson.hints,
        explanation: lesson.explanation,
        questions: lesson.questions,
        checks: lesson.checks,
      );

  factory CatalogProblem.fromJson(Map<String, Object?> json) {
    String text(String key, int limit) {
      final value = json[key] ?? '';
      if (value is! String || value.length > limit) {
        throw FormatException('Invalid $key');
      }
      return value;
    }

    List<String> texts(String key, int count, int limit) {
      final value = json[key] ?? const <Object?>[];
      if (value is! List ||
          value.length > count ||
          value.any((item) => item is! String || item.length > limit)) {
        throw FormatException('Invalid $key');
      }
      return List.unmodifiable(value.cast<String>());
    }

    BlindValueKind kind(Object? name) => BlindValueKind.values.firstWhere(
      (value) => value.name == name,
      orElse: () => throw const FormatException('Unknown value type'),
    );
    final arguments = json['arguments'] ?? const <Object?>[];
    if (arguments is! List || arguments.length > 6) {
      throw const FormatException('Invalid arguments');
    }
    final id = text('id', 200);
    if (id.isEmpty) throw const FormatException('Missing id');
    return CatalogProblem(
      id: id,
      title: text('title', 200),
      pattern: text('pattern', 100),
      difficulty: text('difficulty', 20),
      summary: text('summary', 400),
      statement: text('statement', 8000),
      example: text('example', 4000),
      constraints: text('constraints', 4000),
      edgeCases: texts('edgeCases', 10, 400),
      hints: texts('hints', 6, 1000),
      explanation: text('explanation', 8000),
      questions: texts('questions', 5, 1000),
      checks: texts('checks', 5, 1000),
      arguments: [
        for (final item in arguments)
          if (item case {
            'name': final String name,
            'kind': final kindName,
          } when name.length <= 40)
            BlindArgument(name, kind(kindName))
          else
            throw const FormatException('Invalid argument'),
      ],
      result: kind(json['result'] ?? BlindValueKind.integer.name),
      trace: text('trace', 12000),
      sourceUrl: text('sourceUrl', 500),
    );
  }

  final String id, title, pattern, difficulty, summary, statement, example;
  final String constraints, explanation, trace, sourceUrl;
  final List<String> edgeCases, hints, questions, checks;
  final List<BlindArgument> arguments;
  final BlindValueKind result;

  static const addedPrefix = 'added-';

  /// Written from scratch, rather than an edit of a built-in problem.
  bool get isNew => id.startsWith(addedPrefix);

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'pattern': pattern,
    'difficulty': difficulty,
    'summary': summary,
    'statement': statement,
    'example': example,
    'constraints': constraints,
    'edgeCases': edgeCases,
    'hints': hints,
    'explanation': explanation,
    'questions': questions,
    'checks': checks,
    'arguments': [
      for (final item in arguments) {'name': item.name, 'kind': item.kind.name},
    ],
    'result': result.name,
    'trace': trace,
    'sourceUrl': sourceUrl,
  };

  static final _identifier = RegExp(r'^[a-z][A-Za-z0-9_]*$');
  // Reserved in at least one of the four languages.
  static const _reserved = {
    'and', 'as', 'assert', 'async', 'auto', 'await', 'bool', 'break', 'case',
    'catch', 'char', 'class', 'const', 'continue', 'def', 'default', 'del',
    'delete', 'do', 'double', 'elif', 'else', 'enum', 'except', 'export',
    'extends', 'false', 'finally', 'float', 'for', 'from', 'function', 'global',
    'goto', 'if', 'import', 'in', 'instanceof', 'int', 'is', 'lambda', 'let',
    'long', 'namespace', 'new', 'nonlocal', 'not', 'null', 'operator', 'or',
    'pass', 'private', 'protected', 'public', 'raise', 'return', 'short',
    'signed', 'sizeof', 'solve', 'static', 'struct', 'super', 'switch',
    'template', 'this', 'throw', 'true', 'try', 'typedef', 'typename', 'typeof',
    'union', 'unsigned', 'using', 'var', 'virtual', 'void', 'volatile', 'while',
    'with', 'yield', //
  };

  static bool isSafeUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.contains('.') &&
        uri.userInfo.isEmpty;
  }

  /// Whether it can be saved and read back.
  bool get fits {
    try {
      CatalogProblem.fromJson(toJson());
      return true;
    } on FormatException {
      return false;
    }
  }

  /// What must be fixed before learners can see this problem.
  List<String> get issues => [
    if (hints.length > 6)
      'Keep to 6 hints or fewer.'
    else if (!fits)
      'Some text is too long. Shorten it.',
    if (title.trim().length < 3) 'Add a title.',
    if (title.length > 100) 'Keep the title under 100 characters.',
    if (pattern.trim().isEmpty) 'Choose a pattern.',
    if (!catalogDifficulties.contains(difficulty)) 'Choose a difficulty.',
    if (summary.trim().isEmpty) 'Add a one-line summary.',
    if (statement.trim().length < 20) 'Describe the problem.',
    if (example.trim().isEmpty) 'Add an example.',
    if (constraints.trim().isEmpty) 'Add the limits, or say there are none.',
    if (hints.where((hint) => hint.trim().isNotEmpty).isEmpty)
      'Add at least one hint.',
    if (explanation.trim().length < 20) 'Explain the solution.',
    if (sourceUrl.isNotEmpty && !isSafeUrl(sourceUrl))
      'The link must start with https://.',
    if (isNew) ...[
      if (arguments.isEmpty) 'Add at least one input for the starter code.',
      for (final item in arguments)
        if (!_identifier.hasMatch(item.name) || _reserved.contains(item.name))
          '“${item.name}” can’t be used as an input name.',
      if ({for (final item in arguments) item.name}.length != arguments.length)
        'Give each input a different name.',
    ],
    for (final problem in TraceScript.read(trace).problems)
      'Dry run, ${problem[0].toLowerCase()}${problem.substring(1)}',
  ];

  bool get isReady => issues.isEmpty;

  Blind75Entry toEntry(int number, {Blind75Entry? original}) {
    String pick(List<String> written, int index, String fallback) =>
        index < written.length && written[index].trim().isNotEmpty
        ? written[index].trim()
        : fallback;
    final questions = [
      'Restate $title in your own words. What goes in, and what must come out?',
      'Start with a simple method that works. What work does it repeat, and how could you avoid that?',
      'Trace the example. What changes at each step, and what are the time and space costs?',
      'Write your implementation. Which tricky input would you check first?',
      'Why is your approach always right? When would you use it again?',
    ];
    final checks = [
      'I can say exactly what goes in, what comes out, and what happens for a tricky input.',
      'I have a method that works, and I can say why each step is safe.',
      'My trace matches the example, and I know the time and extra space.',
      'I read my code against the example. Saving it does not test it.',
      'I can explain the idea and one easy mistake in my own words.',
    ];
    final starters = isNew && arguments.isNotEmpty
        ? Blind75Entry(
            number: 0,
            title: title,
            slug: '',
            pattern: pattern,
            phase: '',
            difficulty: difficulty,
            lesson: _blank,
            arguments: arguments,
            result: result,
          )
        : null;
    final lesson = Lesson(
      id: id,
      title: title.trim(),
      pattern: pattern,
      summary: summary.trim(),
      statement: statement.trim(),
      example: example.trim(),
      constraints: constraints.trim(),
      questions: [
        for (var i = 0; i < 5; i++) pick(this.questions, i, questions[i]),
      ],
      checks: [for (var i = 0; i < 5; i++) pick(this.checks, i, checks[i])],
      hints: [
        for (final hint in hints)
          if (hint.trim().isNotEmpty) hint.trim(),
      ],
      explanation: explanation.trim(),
      edgeCases: [
        for (final edge in edgeCases)
          if (edge.trim().isNotEmpty) edge.trim(),
      ],
      trace: TraceScript.read(trace).script,
      sourceUrl: sourceUrl,
      starters: {
        if (starters != null)
          for (final language in CodeLanguage.values)
            language: starters.starter(language),
      },
    );
    return Blind75Entry(
      number: original?.number ?? number,
      title: lesson.title,
      slug: original?.slug ?? id,
      pattern: original?.pattern ?? pattern,
      phase: original?.phase ?? 'New problems',
      difficulty: difficulty,
      lesson: lesson,
      arguments: original?.arguments ?? arguments,
      result: original?.result ?? result,
    );
  }

  static const _blank = Lesson(
    id: '',
    title: '',
    pattern: '',
    summary: '',
    statement: '',
    example: '',
    constraints: '',
    questions: [],
    checks: [],
    hints: [],
    explanation: '',
  );
}

/// What learners see: which parts are hidden, plus new and edited problems.
/// The app ships with [Catalog.new]; the admin panel publishes replacements.
class Catalog {
  Catalog({
    Set<String> hidden = defaultHidden,
    List<CatalogProblem> problems = const [],
    this.defaultSteps = 3,
    this.announcement = '',
  }) : hidden = Set.unmodifiable(hidden),
       problems = List.unmodifiable(problems);

  /// Version 1 of the public app is about solving problems. The courses are
  /// finished but wait behind this switch.
  static const defaultHidden = {CatalogKey.courses};
  static const schema = 1, maxLength = 850000, maxProblems = 500;
  static const maxAnnouncement = 200;

  final Set<String> hidden;
  final List<CatalogProblem> problems;

  /// Steps for a learner's first problem: 3 (short) or 5 (full).
  final int defaultSteps;
  final String announcement;

  /// Reads a published catalog. A problem this version of the app cannot read
  /// is left out, unless [strict]: the admin's own copy must not lose any.
  factory Catalog.parse(String data, {bool strict = false}) {
    if (data.length > maxLength) throw const FormatException('Too large');
    final Object? json = jsonDecode(data);
    if (json is! Map<String, Object?> || json['schema'] != schema) {
      throw const FormatException('Unknown catalog version');
    }
    final hidden = json['hidden'], problems = json['problems'];
    final steps = json['defaultSteps'], announcement = json['announcement'];
    if (hidden is! List ||
        hidden.length > 2000 ||
        hidden.any((key) => key is! String || key.length > 220) ||
        problems is! List ||
        problems.length > maxProblems ||
        (steps != 3 && steps != 5) ||
        announcement is! String ||
        announcement.length > maxAnnouncement) {
      throw const FormatException('Invalid catalog');
    }
    final read = <CatalogProblem>[];
    for (final item in problems) {
      try {
        if (item is! Map<String, Object?>) {
          throw const FormatException('Invalid problem');
        }
        read.add(CatalogProblem.fromJson(item));
      } on FormatException {
        if (strict) rethrow;
      }
    }
    if ({for (final item in read) item.id}.length != read.length) {
      throw const FormatException('Repeated problem');
    }
    return Catalog(
      hidden: hidden.cast<String>().toSet(),
      problems: read,
      defaultSteps: steps as int,
      announcement: announcement,
    );
  }

  /// The same content always gives the same text, so drafts can be compared.
  String encode() => _encoded;
  late final String _encoded = jsonEncode({
    'schema': schema,
    'hidden': hidden.toList()..sort(),
    'problems': [
      for (final item in [...problems]..sort((a, b) => a.id.compareTo(b.id)))
        item.toJson(),
    ],
    'defaultSteps': defaultSteps,
    'announcement': announcement,
  });

  Catalog copyWith({
    Set<String>? hidden,
    List<CatalogProblem>? problems,
    int? defaultSteps,
    String? announcement,
  }) => Catalog(
    hidden: hidden ?? this.hidden,
    problems: problems ?? this.problems,
    defaultSteps: defaultSteps ?? this.defaultSteps,
    announcement: announcement ?? this.announcement,
  );

  Catalog setShown(Iterable<String> keys, bool shown) => copyWith(
    hidden: shown ? hidden.difference(keys.toSet()) : {...hidden, ...keys},
  );

  Catalog withProblem(CatalogProblem problem) => copyWith(
    problems: [
      for (final item in problems)
        if (item.id != problem.id) item,
      problem,
    ],
  );

  /// Removes a new problem, or puts a built-in one back to its own text.
  Catalog withoutProblem(String id) => copyWith(
    problems: [
      for (final item in problems)
        if (item.id != id) item,
    ],
    hidden: id.startsWith(CatalogProblem.addedPrefix)
        ? hidden.difference({CatalogKey.problem(id)})
        : hidden,
  );

  CatalogProblem? problem(String id) =>
      problems.where((item) => item.id == id).firstOrNull;

  bool shows(String key) => !hidden.contains(key);

  bool showsCourse(String id) =>
      shows(CatalogKey.courses) && shows(CatalogKey.course(id));

  static final _originals = {
    for (final entry in mastery300Entries) entry.lesson.id: entry,
  };
  static final _builtInIds = {for (final lesson in allLessons) lesson.id};

  // An unfinished problem is left out instead of breaking the app.
  late final Map<String, Blind75Entry> _written = {
    for (final (index, item)
        in problems
            .where(
              (item) =>
                  item.isReady && (item.isNew || _builtInIds.contains(item.id)),
            )
            .indexed)
      item.id: item.toEntry(index + 1, original: _originals[item.id]),
  };

  late final Map<String, Lesson> _lessons = {
    for (final lesson in allLessons)
      lesson.id: _written[lesson.id]?.lesson ?? lesson,
    for (final MapEntry(key: id, value: entry) in _written.entries)
      id: entry.lesson,
  };

  /// Every problem that can be opened, hidden ones included, so saved work
  /// never disappears when something is hidden.
  late final List<Lesson> lessons = List.unmodifiable(_lessons.values);

  Lesson? lesson(String? id) => _lessons[id];

  static String? difficultyOf(String id) => _originals[id]?.difficulty;

  /// Size when stored, in bytes. Firestore refuses very large documents.
  late final int size = utf8.encode(encode()).length;

  bool showsProblem(String id) =>
      shows(CatalogKey.problem(id)) && _lessons.containsKey(id);

  late final List<Lesson> visibleLessons = [
    for (final lesson in lessons)
      if (showsProblem(lesson.id)) lesson,
  ];

  /// [source] with edits applied and hidden problems left out.
  List<Blind75Entry> entries(Iterable<Blind75Entry> source) => [
    for (final entry in source)
      if (showsProblem(entry.lesson.id)) _written[entry.lesson.id] ?? entry,
  ];

  late final List<Blind75Entry> addedEntries = [
    for (final entry in _written.values)
      if (entry.lesson.id.startsWith(CatalogProblem.addedPrefix) &&
          showsProblem(entry.lesson.id))
        entry,
  ];

  late final Map<int, List<Lesson>> _pathLessons = {
    for (final path in PracticePath.all)
      path.index: path.index == PracticePath.added
          ? [for (final entry in addedEntries) entry.lesson]
          : [
              for (final lesson in PracticePath.builtIn(path.index))
                if (showsProblem(lesson.id)) _lessons[lesson.id]!,
            ],
  };

  List<Lesson> pathLessons(int index) => _pathLessons[index] ?? const [];

  late final List<PracticePath> paths = [
    for (final path in PracticePath.all)
      if (shows(CatalogKey.path(path.index)) &&
          pathLessons(path.index).isNotEmpty)
        path,
  ];

  /// The learner's chosen path, or the first one when theirs is hidden.
  PracticePath path(int chosen) =>
      paths.where((path) => path.index == chosen).firstOrNull ?? paths.first;

  /// What must be fixed before this can be published.
  List<String> get issues => [
    for (final item in problems)
      if (shows(CatalogKey.problem(item.id)) && !item.isReady)
        '${item.title.trim().isEmpty ? 'Untitled problem' : item.title.trim()}: ${item.issues.first}',
    if (paths.isEmpty) 'Show at least one practice path with a problem in it.',
    if (size > maxLength)
      'There is too much text to publish. Remove a few added problems.',
  ];

  /// The public copy. New problems that are hidden stay private, unless
  /// learners may already have work on them.
  Catalog forPublishing(Catalog? live) {
    final keep = [
      for (final item in problems)
        if (!item.isNew ||
            shows(CatalogKey.problem(item.id)) ||
            live?.problem(item.id) != null)
          // A half-finished hidden edit must not replace a working one.
          item.isReady ? item : live?.problem(item.id),
    ].nonNulls.toList();
    final ids = {for (final item in keep) CatalogKey.problem(item.id)};
    return copyWith(
      problems: keep,
      hidden: {
        for (final key in hidden)
          if (!key.startsWith('problem:${CatalogProblem.addedPrefix}') ||
              ids.contains(key))
            key,
      },
    );
  }
}
