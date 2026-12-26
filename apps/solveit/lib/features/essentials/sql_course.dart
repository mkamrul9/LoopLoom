part 'sql_course_lessons.dart';

/// A standalone, SQLite-flavoured course. Its animations are in
/// `sql_animations.dart`.
class SqlLesson {
  const SqlLesson({
    required this.id,
    required this.unit,
    required this.title,
    required this.summary,
    required this.concept,
    required this.why,
    required this.when,
    required this.operation,
    required this.sql,
    required this.result,
    required this.application,
    required this.appCode,
    required this.alternative,
    required this.pitfall,
    required this.check,
    required this.answer,
  });

  final String id, unit, title, summary, concept, why, when, operation;
  final String sql, result, application, appCode, alternative, pitfall;
  final String check, answer;
}

const sqlCourseUnits = <String>[
  'Foundations',
  'Reading data',
  'Relationships',
  'Reliable changes',
  'Performance & design',
  'Application practice',
];
