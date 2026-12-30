import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/blind75_curriculum.dart';
import '../../data/catalog.dart';
import '../../domain/lesson.dart';
import '../../domain/trace_script.dart';
import '../../ui/app_theme.dart';
import '../patterns/dry_run.dart';
import '../patterns/trace_run.dart';
import 'admin_controller.dart';
import 'admin_screen.dart' show confirm, previewAsLearner;

/// A permanent ID: learners' saved work points at it, so it never depends on
/// the title.
String newProblemId() {
  final random = Random.secure();
  const letters = 'abcdefghjkmnpqrstuvwxyz23456789';
  final code = [
    for (var i = 0; i < 12; i++) letters[random.nextInt(letters.length)],
  ].join();
  return '${CatalogProblem.addedPrefix}$code';
}

const _kindNames = {
  BlindValueKind.integer: 'Whole number',
  BlindValueKind.boolean: 'True or false',
  BlindValueKind.integerList: 'List of numbers',
  BlindValueKind.text: 'Text',
  BlindValueKind.textList: 'List of texts',
  BlindValueKind.integerMatrix: 'Grid of numbers',
  BlindValueKind.textMatrix: 'Grid of letters',
  BlindValueKind.textListMatrix: 'List of text lists',
  BlindValueKind.decimalList: 'List of decimals',
};

const _traceExample = '''goal: Find two numbers that add to 9
row: 2, 7, 11, 15
Look at 2 | It needs a 7. We have not seen one, so save 2. | i=0 | saved: 2
Look at 7 | It needs a 2. That is saved. | i=1 | saved: 2
Return both places | 2 is at 0 and 7 is at 1. | done=0,1 | answer: [0, 1]''';

class ProblemEditor extends StatefulWidget {
  const ProblemEditor({super.key, required this.admin, required this.problem});
  final AdminController admin;
  final CatalogProblem problem;

  @override
  State<ProblemEditor> createState() => _ProblemEditorState();
}

class _ProblemEditorState extends State<ProblemEditor> {
  CatalogProblem get _start => widget.problem;
  bool get _isNew => _start.isNew;

  late final _title = _field(_start.title);
  late final _summary = _field(_start.summary);
  late final _statement = _field(_start.statement);
  late final _example = _field(_start.example);
  late final _constraints = _field(_start.constraints);
  late final _edgeCases = _field(_start.edgeCases.join('\n'));
  late final _hints = [for (final hint in _start.hints) _field(hint)];
  late final _explanation = _field(_start.explanation);
  late final _sourceUrl = _field(_start.sourceUrl);
  late final _trace = _field(_start.trace);
  late final _questions = [
    for (var i = 0; i < 5; i++) _at(_start.questions, i),
  ];
  late final _checks = [for (var i = 0; i < 5; i++) _at(_start.checks, i)];
  late final List<(TextEditingController, BlindValueKind)> _arguments = [
    for (final item in _start.arguments) (_field(item.name), item.kind),
  ];
  late String _pattern = _start.pattern, _difficulty = _start.difficulty;
  late BlindValueKind _result = _start.result;
  CodeLanguage _starterLanguage = CodeLanguage.python;

  final _fields = <TextEditingController>[];

  TextEditingController _field(String text) {
    final field = TextEditingController(text: text)..addListener(_typed);
    _fields.add(field);
    return field;
  }

  TextEditingController _at(List<String> texts, int index) =>
      _field(index < texts.length ? texts[index] : '');

  void _typed() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    if (_hints.isEmpty) _hints.add(_field(''));
    if (_isNew && _arguments.isEmpty) {
      _arguments.add((_field('nums'), BlindValueKind.integerList));
    }
  }

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  static List<String> _texts(Iterable<TextEditingController> fields) => [
    for (final field in fields)
      if (field.text.trim().isNotEmpty) field.text.trim(),
  ];

  /// Keeps empty places, because each one belongs to a step.
  static List<String> _slots(List<TextEditingController> fields) =>
      fields.every((field) => field.text.trim().isEmpty)
      ? const []
      : [for (final field in fields) field.text.trim()];

  CatalogProblem get _current => CatalogProblem(
    id: _start.id,
    title: _title.text.trim(),
    pattern: _pattern,
    difficulty: _difficulty,
    summary: _summary.text.trim(),
    statement: _statement.text.trim(),
    example: _example.text.trim(),
    constraints: _constraints.text.trim(),
    edgeCases: [
      for (final line in _edgeCases.text.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ],
    hints: _texts(_hints),
    explanation: _explanation.text.trim(),
    questions: _slots(_questions),
    checks: _slots(_checks),
    arguments: _isNew
        ? [
            for (final (name, kind) in _arguments)
              BlindArgument(name.text.trim(), kind),
          ]
        : const [],
    result: _result,
    trace: _trace.text.trim(),
    sourceUrl: _sourceUrl.text.trim(),
  );

  late final String _opened = '${_current.toJson()}';
  bool get _changed => '${_current.toJson()}' != _opened;

  void _save() {
    final problem = _current;
    if (!problem.fits) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Some text is too long, so this can’t be saved yet.'),
          ),
        );
      return;
    }
    widget.admin.change(widget.admin.draft.withProblem(problem));
    Navigator.pop(context);
  }

  Future<void> _leave() async {
    if (!_changed ||
        await confirm(
          context,
          title: 'Leave without saving?',
          message: 'Your edits to this problem will be lost.',
          action: 'Leave',
        )) {
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _remove() async {
    if (!await confirm(
      context,
      title: _isNew ? 'Delete this problem?' : 'Use the original text?',
      message: _isNew
          ? 'Learners lose access to it after you publish. To keep their work reachable, hide it instead.'
          : 'Your edits to this problem are removed.',
      action: _isNew ? 'Delete' : 'Use the original',
    )) {
      return;
    }
    widget.admin.change(widget.admin.draft.withoutProblem(_start.id));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    _opened;
    final problem = _current;
    final issues = problem.issues;
    final stored = widget.admin.draft.problem(_start.id) != null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: _leave,
          ),
          title: Text(
            _isNew && !stored
                ? 'New problem'
                : _title.text.trim().isEmpty
                ? 'Edit problem'
                : _title.text.trim(),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                key: const Key('editor-save'),
                onPressed: _changed ? _save : null,
                child: Text(issues.isEmpty ? 'Save' : 'Save unfinished'),
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 48),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _status(issues),
                  const SizedBox(height: 20),
                  ..._basics(),
                  if (_isNew) ..._starter(problem),
                  ..._help(),
                  ..._dryRun(),
                  _advanced(),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('editor-preview'),
                        onPressed: issues.isEmpty
                            ? () => previewAsLearner(
                                context,
                                Catalog().withProblem(problem),
                                problem.id,
                              )
                            : null,
                        icon: const Icon(Icons.visibility_outlined, size: 20),
                        label: const Text('Preview as a learner'),
                      ),
                      if (stored)
                        TextButton(
                          key: const Key('editor-remove'),
                          onPressed: _remove,
                          child: Text(
                            _isNew
                                ? 'Delete problem'
                                : 'Go back to the original',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _status(List<String> issues) => Container(
    key: const Key('editor-status'),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: issues.isEmpty
          ? context.palette.accentWash
          : context.palette.recess,
      borderRadius: BorderRadius.circular(12),
    ),
    child: issues.isEmpty
        ? const Text('Ready to publish.')
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                issues.length == 1
                    ? '1 thing left'
                    : '${issues.length} things left',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              for (final issue in issues.take(4)) Text('• $issue'),
              if (issues.length > 4) Text('…and ${issues.length - 4} more'),
            ],
          ),
  );

  Widget _heading(String text, [String? detail]) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            text,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
        ),
        if (detail != null)
          Text(
            detail,
            style: TextStyle(fontSize: 14, color: context.palette.muted),
          ),
      ],
    ),
  );

  Widget _input(
    TextEditingController field,
    String label, {
    String? help,
    String? hint,
    int lines = 1,
    int? limit,
    bool code = false,
    String? id,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      key: Key('editor-${id ?? label.toLowerCase()}'),
      controller: field,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 10,
      maxLength: limit,
      autocorrect: !code,
      enableSuggestions: !code,
      style: code
          ? const TextStyle(fontFamily: 'monospace', fontSize: 14, height: 1.5)
          : null,
      decoration: InputDecoration(
        labelText: label,
        helperText: help,
        helperMaxLines: 4,
        hintText: hint,
        alignLabelWithHint: true,
        // The limit still applies; the running count is only noise.
        counterText: '',
      ),
    ),
  );

  List<Widget> _basics() => [
    _input(_title, 'Title', limit: 100),
    if (_isNew)
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<String>(
          key: const Key('editor-pattern'),
          initialValue: catalogPatterns.contains(_pattern) ? _pattern : null,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Pattern',
            helperText: 'Sets the animation and the ideas the coach looks for.',
            helperMaxLines: 2,
          ),
          items: [
            for (final pattern in catalogPatterns)
              DropdownMenuItem(value: pattern, child: Text(pattern)),
          ],
          onChanged: (value) => setState(() => _pattern = value ?? _pattern),
        ),
      )
    else
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text('Pattern: $_pattern', style: noteLabel),
      ),
    Align(
      alignment: Alignment.centerLeft,
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        segments: [
          for (final difficulty in catalogDifficulties)
            ButtonSegment(value: difficulty, label: Text(difficulty)),
        ],
        selected: {if (catalogDifficulties.contains(_difficulty)) _difficulty},
        emptySelectionAllowed: true,
        onSelectionChanged: (value) =>
            setState(() => _difficulty = value.firstOrNull ?? _difficulty),
      ),
    ),
    const SizedBox(height: 16),
    _input(_summary, 'One-line summary', id: 'summary', limit: 300),
    _heading(
      'The problem',
      'Write it in your own words. Text from LeetCode and other sites is copyrighted.',
    ),
    _input(_statement, 'What to solve', id: 'statement', lines: 4, limit: 8000),
    _input(
      _example,
      'Example',
      lines: 3,
      limit: 4000,
      code: true,
      hint: 'nums = [2, 7, 11], target = 9\nOutput: [0, 1]',
    ),
    _input(_constraints, 'Limits', id: 'constraints', lines: 2, limit: 4000),
    _input(
      _edgeCases,
      'Edge cases (optional)',
      id: 'edges',
      lines: 2,
      help: 'One per line, up to 10.',
    ),
  ];

  List<Widget> _starter(CatalogProblem problem) => [
    _heading('Starter code', 'Made for all four languages from the inputs.'),
    for (final (index, (name, kind)) in _arguments.indexed)
      Row(
        key: ObjectKey(name),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: _input(
              name,
              'Input ${index + 1}',
              code: true,
              limit: 40,
              id: 'argument-$index',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: _kindMenu(
              'Type',
              kind,
              (value) => setState(() => _arguments[index] = (name, value)),
            ),
          ),
          IconButton(
            tooltip: 'Remove input',
            onPressed: _arguments.length == 1
                ? null
                : () => setState(() => _arguments.removeAt(index)),
            icon: const Icon(Icons.remove_circle_outline),
          ),
        ],
      ),
    Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 14,
      runSpacing: 10,
      children: [
        TextButton.icon(
          onPressed: _arguments.length >= 6
              ? null
              : () => setState(
                  () => _arguments.add((_field(''), BlindValueKind.integer)),
                ),
          icon: const Icon(Icons.add, size: 20),
          label: const Text('Add input'),
        ),
        SizedBox(
          width: 250,
          child: _kindMenu(
            'Returns',
            _result,
            (value) => setState(() => _result = value),
          ),
        ),
      ],
    ),
    const SizedBox(height: 14),
    if (problem.issues.isEmpty || _argumentsReady(problem)) ...[
      Align(
        alignment: Alignment.centerLeft,
        child: DropdownButton<CodeLanguage>(
          value: _starterLanguage,
          items: [
            for (final language in CodeLanguage.values)
              DropdownMenuItem(value: language, child: Text(language.label)),
          ],
          onChanged: (value) =>
              setState(() => _starterLanguage = value ?? _starterLanguage),
        ),
      ),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.palette.recess,
          borderRadius: BorderRadius.circular(12),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Text(
            problem.toEntry(1).lesson.starters[_starterLanguage] ?? '',
            key: const Key('editor-starter'),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ),
      ),
    ],
  ];

  static bool _argumentsReady(CatalogProblem problem) =>
      problem.arguments.isNotEmpty &&
      problem.arguments.every((item) => item.name.isNotEmpty);

  Widget _kindMenu(
    String label,
    BlindValueKind value,
    ValueChanged<BlindValueKind> onChanged,
  ) => DropdownButtonFormField<BlindValueKind>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final MapEntry(key: kind, value: name) in _kindNames.entries)
        DropdownMenuItem(
          value: kind,
          child: Text(name, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (kind) {
      if (kind != null) onChanged(kind);
    },
  );

  List<Widget> _help() => [
    _heading('Hints', 'Learners open them one at a time. Start small.'),
    for (final (index, hint) in _hints.indexed)
      Row(
        key: ObjectKey(hint),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _input(
              hint,
              'Hint ${index + 1}',
              id: 'hint-$index',
              lines: 2,
              limit: 1000,
            ),
          ),
          IconButton(
            tooltip: 'Remove hint',
            onPressed: _hints.length == 1
                ? null
                : () => setState(() => _hints.removeAt(index)),
            icon: const Icon(Icons.remove_circle_outline),
          ),
        ],
      ),
    Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: _hints.length >= 6
            ? null
            : () => setState(() => _hints.add(_field(''))),
        icon: const Icon(Icons.add, size: 20),
        label: const Text('Add hint'),
      ),
    ),
    const SizedBox(height: 10),
    _input(
      _explanation,
      'Solution explained',
      id: 'explanation',
      lines: 4,
      limit: 8000,
      help:
          'Say why it is always right, and state the cost like “O(n) time”. The coach compares it with the learner’s.',
    ),
  ];

  List<Widget> _dryRun() {
    final read = TraceScript.read(_trace.text);
    return [
      _heading(
        'Animated dry run (optional)',
        'Without one, learners see the animation of the pattern.',
      ),
      if (_trace.text.trim().isEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('editor-trace-example'),
            onPressed: () => _trace.text = _traceExample,
            icon: const Icon(Icons.edit_note, size: 20),
            label: const Text('Start from an example'),
          ),
        ),
      _input(
        _trace,
        'Steps',
        id: 'trace',
        lines: 5,
        limit: 12000,
        code: true,
        help:
            'One step per line: title | what happens | marks | what is remembered. Marks: i=0 points at a place, done=0,1 turns places green, off=2 fades one. Places start at 0.',
      ),
      if (read.problems.isNotEmpty)
        for (final problem in read.problems.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              problem,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      if (read.script case final script?)
        TracePreview(key: ValueKey(_trace.text), script: script),
    ];
  }

  Widget _advanced() {
    const steps = ['Understand', 'Approach', 'Trace', 'Code', 'Reflect'];
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('More options'),
        subtitle: const Text('A link, and your own question for each step'),
        childrenPadding: const EdgeInsets.only(top: 8),
        children: [
          _input(
            _sourceUrl,
            'Link to practice it online',
            id: 'link',
            limit: 500,
            hint: 'https://',
          ),
          for (final (index, step) in steps.indexed) ...[
            _input(
              _questions[index],
              '$step: question',
              id: 'question-$index',
              lines: 2,
              limit: 1000,
              help: 'Leave empty to use the standard one.',
            ),
            _input(
              _checks[index],
              '$step: self-check',
              id: 'check-$index',
              lines: 2,
              limit: 1000,
            ),
          ],
        ],
      ),
    );
  }
}

/// Plays a written dry run while it is being edited.
class TracePreview extends StatefulWidget {
  const TracePreview({super.key, required this.script});
  final TraceScript script;

  @override
  State<TracePreview> createState() => _TracePreviewState();
}

class _TracePreviewState extends State<TracePreview>
    with SingleTickerProviderStateMixin {
  late final _player = DryRunPlayer(traceRun(widget.script), this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _player.reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      DryRunView(player: _player, code: ''),
      DryRunControls(player: _player),
    ],
  );
}
