/// Common growth rates for one input of size n, slowest-growing first.
enum Growth {
  constant('O(1)'),
  logarithmic('O(log n)'),
  root('O(√n)'),
  linear('O(n)'),
  linearithmic('O(n log n)'),
  quadratic('O(n²)'),
  cubic('O(n³)'),
  exponential('O(2ⁿ)');

  const Growth(this.label);
  final String label;
}

final _bigO = RegExp(
  r'\b[Oo]\s*\(((?:[^()]|\([^()]*\))*)\)(?:\s+(?:[a-z-]+\s+)?(time|space|memory|output|stack))?',
);
final _timeBefore = RegExp(r'\btime(?: is| of| cost| complexity|:|,|=|\s)*$');
final _spaceBefore = RegExp(r'\b(?:space|memory)(?: is| of| cost|:|,|=|\s)*$');
final _words = RegExp(
  r'\b(constant|logarithmic|linear|quadratic|cubic|exponential)[- ]time\b',
  caseSensitive: false,
);

/// Reads what is inside O(…). Returns null for anything with more than one
/// variable, because sizes can then not be ordered.
Growth? growthOf(String inside) {
  final text = inside
      .toLowerCase()
      .replaceAll('²', '^2')
      .replaceAll('³', '^3')
      .replaceAll('**', '^')
      .replaceAll(RegExp(r'[\s*·×()]'), '');
  return switch (text) {
    '1' => Growth.constant,
    'logn' || 'lgn' || 'log2n' => Growth.logarithmic,
    'sqrtn' || '√n' => Growth.root,
    'n' || '2n' => Growth.linear,
    'nlogn' || 'nlgn' || 'nlog2n' => Growth.linearithmic,
    'n^2' || 'nn' => Growth.quadratic,
    'n^3' => Growth.cubic,
    '2^n' => Growth.exponential,
    _ => null,
  };
}

enum _Kind { time, space, unclear }

_Kind _kindOf(String text, RegExpMatch match) {
  if (match[2] case final word?) {
    return word == 'time' ? _Kind.time : _Kind.space;
  }
  final after = text.substring(match.end).trimLeft().toLowerCase();
  if (RegExp('^(extra|additional|auxiliary|working|call)').hasMatch(after)) {
    return _Kind.space;
  }
  final before = text.substring(0, match.start).toLowerCase();
  if (_timeBefore.hasMatch(before)) return _Kind.time;
  return _spaceBefore.hasMatch(before) ? _Kind.space : _Kind.unclear;
}

/// Every time cost in [text]. A null means one was there but not readable.
List<Growth?> _times(String text) => [
  for (final match in _bigO.allMatches(text))
    if (_kindOf(text, match) == _Kind.time) growthOf(match[1]!),
  for (final match in _words.allMatches(text))
    Growth.values.byName(match[1]!.toLowerCase()),
];

/// The fastest time the written solution reaches. Null when any cost in it
/// could mean something else: a wrong comparison is worse than none.
Growth? solutionTime(String explanation) {
  final times = _times(explanation);
  if (times.isEmpty ||
      times.contains(null) ||
      _bigO
          .allMatches(explanation)
          .any((match) => _kindOf(explanation, match) == _Kind.unclear)) {
    return null;
  }
  return times.nonNulls.reduce((a, b) => a.index <= b.index ? a : b);
}

/// The time the learner states for their own method, or null when unclear.
/// With several, the last one wins: people describe the slow way first.
Growth? claimedTime(String answer) {
  final times = _times(answer);
  if (times.isNotEmpty) return times.last;
  final all = _bigO.allMatches(answer).toList();
  return all.length == 1 && _kindOf(answer, all.single) == _Kind.unclear
      ? growthOf(all.single[1]!)
      : null;
}

/// A comparison, not a grade: a slower method can still be correct.
String? compareTime(Growth? claimed, Growth? solution) {
  if (claimed == null || solution == null) return null;
  if (claimed.index > solution.index) {
    return 'You said ${claimed.label} time. There is a faster way for this one. What work does yours repeat?';
  }
  if (claimed.index < solution.index) {
    return 'You said ${claimed.label} time. That is faster than the written solution. Does it still look at everything it needs?';
  }
  return 'Your ${claimed.label} time matches the written solution.';
}
