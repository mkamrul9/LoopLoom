// Exports authored lesson text for training the on-device coach.
// Run from apps/solveit: dart run tool/export_coach_corpus.dart <output.json>
import 'dart:convert';
import 'dart:io';

import 'package:reasonmint/data/lesson_catalog.dart';

void main(List<String> args) {
  File(args.single).writeAsStringSync(
    jsonEncode([
      for (final lesson in allLessons)
        {
          'id': lesson.id,
          'title': lesson.title,
          'pattern': lesson.pattern,
          'summary': lesson.summary,
          'statement': lesson.statement,
          'checks': lesson.checks,
          'hints': lesson.hints,
          'explanation': lesson.explanation,
        },
    ]),
  );
}
