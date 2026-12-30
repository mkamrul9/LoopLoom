import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/lesson.dart';
import 'time_cost.dart';

/// One label with the model's probability for it.
typedef Reading = ({String label, double confidence});

/// The small bundled model that recognises which technique a sentence
/// describes and which part of an answer it is. It runs in memory, sends
/// nothing anywhere, and cannot tell whether an answer is correct.
///
/// Trained by services/on_device_coach/train.py; keep tokenisation in step.
class AnswerReader {
  AnswerReader._(
    this._tokens,
    this._vectors,
    this._dims,
    this._bias,
    this._technique,
    this._part,
  );

  factory AnswerReader.fromBytes(Uint8List bytes) {
    if (bytes.length < 8 || ascii.decode(bytes.sublist(0, 4)) != 'RMC1') {
      throw const FormatException('Unknown coach model');
    }
    final headerSize = ByteData.sublistView(
      bytes,
      4,
      8,
    ).getUint32(0, Endian.little);
    final meta =
        jsonDecode(ascii.decode(bytes.sublist(8, 8 + headerSize)))
            as Map<String, dynamic>;
    final tokens = (meta['tokens'] as List).cast<String>();
    final dims = meta['dims'] as int;
    var offset = 8 + headerSize;
    Int8List take(int length) {
      final part = Int8List.sublistView(bytes, offset, offset + length);
      offset += length;
      return part;
    }

    final vectors = take(tokens.length * dims);
    _Head head(String name) {
      final spec = meta[name] as Map<String, dynamic>;
      final phrases = (spec['phrases'] as List).cast<String>();
      final labels = (spec['labels'] as List).cast<String>();
      return _Head(
        labels,
        {for (final (i, phrase) in phrases.indexed) phrase: i},
        take((phrases.length + dims + 1) * labels.length),
        (spec['unit'] as num).toDouble(),
      );
    }

    return AnswerReader._(
      {for (final (i, token) in tokens.indexed) token: i},
      vectors,
      dims,
      (meta['bias'] as num).toDouble(),
      head('technique'),
      head('parts'),
    );
  }

  static AnswerReader? _loaded;
  static Future<AnswerReader?>? _loading;
  static AnswerReader? get loaded => _loaded;

  /// Returns null if the model cannot be read. Practice works without it.
  static Future<AnswerReader?> load() => _loading ??= () async {
    try {
      final data = await rootBundle.load('assets/coach/model.bin');
      return _loaded = AnswerReader.fromBytes(Uint8List.sublistView(data));
    } catch (error) {
      debugPrint('On-device coach unavailable: $error');
      return null;
    }
  }();

  static final _piece = RegExp(r'[a-z0-9]+|[!-/:-@\[-`{-~]');
  static final _word = RegExp(r'[a-z]+|[0-9]+|[!-/:-@\[-`{-~]');
  static final _suffix = RegExp(r'(ing|ed|es|s)$');
  static final _number = RegExp(r'^[0-9]+$');

  final Map<String, int> _tokens;
  final Int8List _vectors;
  final int _dims;
  final double _bias;
  final _Head _technique, _part;

  Reading technique(String text) => _best(_technique, text);
  Reading part(String text) => _best(_part, text);

  @visibleForTesting
  List<double> techniqueScores(String text) => _scores(_technique, text);
  @visibleForTesting
  List<double> partScores(String text) => _scores(_part, text);

  Reading _best(_Head head, String text) {
    final scores = _scores(head, text);
    var top = 0;
    for (var i = 1; i < scores.length; i++) {
      if (scores[i] > scores[top]) top = i;
    }
    return (label: head.labels[top], confidence: scores[top]);
  }

  List<int> _tokenize(String text) {
    final ids = <int>[];
    for (final match in _piece.allMatches(text.toLowerCase())) {
      final word = match[0]!;
      // Long unbroken input is not prose; skipping it bounds the work.
      if (word.length > 100) continue;
      final pieces = <int>[];
      var start = 0;
      while (start < word.length) {
        int? id;
        var end = word.length;
        for (; end > start; end--) {
          id = _tokens['${start > 0 ? '##' : ''}${word.substring(start, end)}'];
          if (id != null) break;
        }
        if (id == null) {
          pieces.clear();
          break;
        }
        pieces.add(id);
        start = end;
      }
      ids.addAll(pieces);
    }
    return ids;
  }

  Set<String> _phrases(String text) {
    final words = [
      for (final match in _word.allMatches(text.toLowerCase()))
        _number.hasMatch(match[0]!) ? '#' : match[0]!,
    ];
    final stems = [
      for (final word in words)
        word.length > 4 ? word.replaceFirst(_suffix, '') : word,
    ];
    return {
      for (final stem in stems) 'u$stem',
      for (var i = 1; i < stems.length; i++) 'b${stems[i - 1]}_${stems[i]}',
      if (stems.isNotEmpty) ...[
        's${stems.first}',
        'len${min(6, words.length ~/ 4)}',
      ],
      if (words.where((word) => word == '#').length >= 3) 'many#',
    };
  }

  List<double> _scores(_Head head, String text) {
    final classes = head.labels.length;
    final logits = List<double>.filled(classes, 0);
    void add(int row, double value) {
      final start = row * classes;
      for (var c = 0; c < classes; c++) {
        logits[c] += value * head.weights[start + c] * head.unit;
      }
    }

    final hits = [for (final phrase in _phrases(text)) ?head.phrases[phrase]];
    for (final row in hits) {
      add(row, 1 / sqrt(hits.length));
    }
    final ids = _tokenize(text);
    if (ids.isNotEmpty) {
      final mean = List<double>.filled(_dims, 0);
      for (final id in ids) {
        for (var d = 0; d < _dims; d++) {
          mean[d] += _vectors[id * _dims + d];
        }
      }
      final norm = max(sqrt(mean.fold(0.0, (sum, v) => sum + v * v)), 1e-6);
      for (var d = 0; d < _dims; d++) {
        add(head.phrases.length + d, mean[d] / norm);
      }
    }
    add(head.phrases.length + _dims, _bias);
    final top = logits.reduce(max);
    final exps = [for (final logit in logits) exp(logit - top)];
    final total = exps.reduce((a, b) => a + b);
    return [for (final value in exps) value / total];
  }
}

class _Head {
  const _Head(this.labels, this.phrases, this.weights, this.unit);
  final List<String> labels;
  final Map<String, int> phrases;
  final Int8List weights;
  final double unit;
}

/// What the coach noticed in one saved answer. Never a verdict.
class CoachNotes {
  const CoachNotes({
    required this.points,
    required this.question,
    this.remark,
    this.cost,
  });

  /// Parts a good answer has at this step, and whether each was noticed.
  final List<({String label, bool noticed})> points;
  final String? remark;

  /// The learner's stated time compared with the written solution.
  final String? cost;
  final String question;
}

const _techniqueNames = {
  'hashing': 'a hash map or set',
  'two_pointers': 'two pointers',
  'sliding_window': 'a sliding window',
  'prefix_sum': 'running totals',
  'binary_search': 'binary search',
  'stack': 'a stack',
  'linked_list': 'relinking list nodes',
  'tree': 'walking the tree',
  'trie': 'a trie',
  'heap': 'a heap',
  'backtracking': 'backtracking',
  'graph': 'graph search',
  'dp': 'dynamic programming',
  'greedy': 'a greedy choice',
  'intervals': 'comparing intervals',
  'bits': 'bit operations',
  'math': 'arithmetic on the values',
  'sorting': 'sorting',
  'brute_force': 'checking every option',
};

const _whyQuestions = {
  'hashing':
      'What do you store, and why look it up before adding the current item?',
  'two_pointers':
      'How do you know which pointer to move, and why is nothing missed?',
  'sliding_window': 'What makes the window invalid, and how do you fix it?',
  'prefix_sum': 'How do two running totals give you the part in between?',
  'binary_search': 'Why is it safe to throw away one half each time?',
  'stack': 'What does everything still on the stack have in common?',
  'linked_list':
      'Which link would you lose if you changed the pointers in the wrong order?',
  'tree': 'What does each node need from its children, or from its parent?',
  'trie': 'What does reaching a node tell you about the letters so far?',
  'heap': 'Why is the item at the top always the right one to take or drop?',
  'backtracking': 'What do you undo before trying the next choice?',
  'graph': 'When do you mark something as visited, and why then?',
  'dp':
      'What does one saved result mean, and which earlier results does it need?',
  'greedy': 'Why can the best choice now never hurt you later?',
  'intervals':
      'After sorting, why is it enough to compare with the previous interval?',
  'bits': 'What does each bit operation keep, and what does it remove?',
  'math': 'Which rule guarantees the result, and could it overflow?',
};

const _partLabels = {
  'contract': 'Input and output',
  'edge_case': 'A tricky case',
  'plan': 'Your method',
  'reason': 'Why it works',
  'complexity': 'Time and memory',
  'trace': 'Step by step values',
};

const _partQuestions = {
  'contract': 'What exactly goes in, and what should come out?',
  'edge_case':
      'Which input could break this? Try empty, a single item, or repeats.',
  'plan': 'What does your method do with each item?',
  'reason': 'Why does this always give the right answer?',
  'complexity': 'How do time and memory grow as the input gets bigger?',
  'trace': 'Take the example. What changes at each step?',
};

/// Maps a lesson's pattern name to a technique label, or null if unclear.
String? techniqueForPattern(String pattern) {
  const keys = [
    ('trie', 'trie'),
    ('window', 'sliding_window'),
    ('prefix', 'prefix_sum'),
    ('two pointer', 'two_pointers'),
    ('binary search', 'binary_search'),
    ('stack', 'stack'),
    ('linked', 'linked_list'),
    ('tree', 'tree'),
    ('heap', 'heap'),
    ('backtrack', 'backtracking'),
    ('interval', 'intervals'),
    ('graph', 'graph'),
    ('grid', 'graph'),
    ('dynamic', 'dp'),
    ('greedy', 'greedy'),
    ('bit', 'bits'),
    ('math', 'math'),
    ('hash', 'hashing'),
    ('map', 'hashing'),
  ];
  final name = pattern.toLowerCase();
  return keys.where((key) => name.contains(key.$1)).firstOrNull?.$2;
}

// Chosen by cross-validation: about 9 in 10 readings above these are right.
const _techniqueConfidence = .5, _partConfidence = .6;
final _bigO = RegExp(r'\bO\s*\(', caseSensitive: false);
final _sentenceEnd = RegExp(r'(?<=[.?!;])\s+|\n+');

CoachNotes coachNotes({
  required AnswerReader reader,
  required Lesson lesson,
  required CoachingStage stage,
  required String answer,
}) {
  if (stage == CoachingStage.code) return _codeNotes(answer);
  final expected = switch (stage) {
    CoachingStage.understand => const ['contract', 'edge_case'],
    CoachingStage.approach => const ['plan', 'reason', 'complexity'],
    CoachingStage.trace => const ['trace', 'complexity'],
    _ => const ['reason', 'complexity'],
  };
  final found = <String>{};
  final techniques = <String, double>{};
  for (final sentence in answer.split(_sentenceEnd).take(60)) {
    final clauses = sentence
        .split(',')
        .where((clause) => clause.trim().split(' ').length >= 4);
    for (final text in {sentence, ...clauses}) {
      if (text.trim().length < 3) continue;
      if (_bigO.hasMatch(text)) found.add('complexity');
      final part = reader.part(text);
      if (part.label == 'vague' && part.confidence >= _partConfidence) continue;
      if (part.confidence >= _partConfidence) found.add(part.label);
      final technique = reader.technique(text);
      if (technique.confidence >= _techniqueConfidence) {
        techniques[technique.label] = max(
          techniques[technique.label] ?? 0,
          technique.confidence,
        );
      }
    }
  }
  final claimed = claimedTime(answer);
  if (claimed != null) found.add('complexity');
  final lessonTechnique = techniqueForPattern(lesson.pattern);
  String? remark;
  if (stage == CoachingStage.approach && techniques.isNotEmpty) {
    found.add('plan');
    final heard = techniques.containsKey(lessonTechnique)
        ? lessonTechnique!
        : techniques.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    remark = 'It sounds like you are using ${_techniqueNames[heard]}.';
    if (heard == 'brute_force') {
      remark =
          '$remark That is a fair starting point. What work does it repeat?';
    } else if (lessonTechnique != null && heard != lessonTechnique) {
      remark =
          '$remark This lesson is about another idea, but yours may work too. Test it on the example.';
    }
  }
  final missing = expected.where((part) => !found.contains(part)).firstOrNull;
  return CoachNotes(
    points: [
      for (final part in expected)
        (label: _partLabels[part]!, noticed: found.contains(part)),
    ],
    remark: remark,
    cost: stage == CoachingStage.understand
        ? null
        : compareTime(claimed, solutionTime(lesson.explanation)),
    question: switch (missing) {
      null => 'What would you say if an interviewer asked, “Are you sure?”',
      'reason' when stage == CoachingStage.approach =>
        _whyQuestions[lessonTechnique] ?? _partQuestions['reason']!,
      _ => _partQuestions[missing]!,
    },
  );
}

/// Simple text checks for a draft. Nothing here runs or parses the code.
CoachNotes _codeNotes(String code) {
  final open = <String>[];
  var balanced = true;
  const pairs = {')': '(', ']': '[', '}': '{'};
  final plain = code.replaceAll(
    RegExp(r'''"(\\.|[^"\\\n])*"|'(\\.|[^'\\\n])*'|//.*|#.*'''),
    '',
  );
  for (final char in plain.split('')) {
    if (pairs.containsValue(char)) {
      open.add(char);
    } else if (pairs[char] case final opener?) {
      if (open.isEmpty || open.removeLast() != opener) balanced = false;
    }
  }
  balanced = balanced && open.isEmpty;
  final returns = RegExp(r'\breturn\b').hasMatch(plain);
  return CoachNotes(
    points: [
      (label: 'Brackets match', noticed: balanced),
      (label: 'Returns a result', noticed: returns),
    ],
    remark: 'I can’t run your code here.',
    question: !balanced
        ? 'One bracket looks unmatched. Can you find it?'
        : !returns
        ? 'Where does your code hand back the answer, or does it change the input in place?'
        : 'Read it line by line with the example. Does each variable hold what you expect?',
  );
}
