import 'package:flutter_test/flutter_test.dart';
import 'package:reasonmint/data/lesson_catalog.dart';
import 'package:reasonmint/features/coaching/time_cost.dart';

void main() {
  test('reads common ways to write a time cost', () {
    const cases = {
      'It takes O(n) time and O(1) space.': Growth.linear,
      'time is O(n log n)': Growth.linearithmic,
      'O(n^2) time': Growth.quadratic,
      'O(n²) time': Growth.quadratic,
      'O(n*n) time': Growth.quadratic,
      'Time complexity: O(log(n)), space O(1)': Growth.logarithmic,
      'runs in linear time': Growth.linear,
      'O(n)': Growth.linear,
      'Brute force is O(n^2) time but a map gives O(n) time': Growth.linear,
      'O(1) expected time': Growth.constant,
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      expect(claimedTime(key), value, reason: key);
    }
  });

  test('stays quiet when the cost is unclear', () {
    for (final text in [
      'I use a map',
      'O(1) space',
      'space is O(n)',
      'uses O(n) extra memory',
      'O(n) and O(1)',
      'O(m * n) time',
      'O(rows * cols)',
      'O(',
    ]) {
      expect(claimedTime(text), isNull, reason: text);
    }
    expect(solutionTime('O(m + n) time'), isNull);
    expect(solutionTime('No cost here'), isNull);
    // One part is linear, but the whole is not.
    expect(
      solutionTime('Each level merges in linear time, yielding O(n log n).'),
      isNull,
    );
    expect(
      solutionTime('O(n) time to count, O(u log k) selection time'),
      isNull,
    );
    expect(compareTime(Growth.linear, null), isNull);
    expect(compareTime(null, Growth.linear), isNull);
  });

  test('compares without grading', () {
    expect(
      compareTime(Growth.quadratic, Growth.linear),
      contains('faster way'),
    );
    expect(compareTime(Growth.linear, Growth.linear), contains('matches'));
    expect(
      compareTime(Growth.constant, Growth.linear),
      contains('Does it still look at everything'),
    );
  });

  test('the written solutions are understood often enough to be useful', () {
    final known = {
      for (final lesson in allLessons)
        lesson: ?solutionTime(lesson.explanation),
    };
    expect(known.length, greaterThan(60));
  });
}
