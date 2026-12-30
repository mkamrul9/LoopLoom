import '../domain/lesson.dart';
import 'faang_roadmap.dart';
import 'interview_lessons.dart';
import 'interview_sprints.dart';
import 'lesson_catalog.dart';
import 'pilot_lessons.dart';

/// A list of problems a learner can follow. [index] is saved in learners'
/// workbooks, so never renumber these.
class PracticePath {
  const PracticePath(this.index, this.name, this.description);
  final int index;
  final String name, description;

  static const added = 8;

  /// Shown in this order. The last one fills up from the admin panel.
  static const all = [
    PracticePath(
      0,
      'Warm-ups',
      'New to this? Start with three short problems.',
    ),
    PracticePath(2, 'Starter 30', 'Easy start, then the most common patterns.'),
    PracticePath(
      3,
      'Blind 75',
      'The classic interview list, grouped by pattern.',
    ),
    PracticePath(
      5,
      'One-week plan',
      'Interview soon? The essentials in seven days.',
    ),
    PracticePath(6, 'Last-day review', 'Seven problems for the day before.'),
    PracticePath(
      7,
      'Big-tech prep',
      'Eight topic blocks for larger-company interviews.',
    ),
    PracticePath(1, 'Intermediate', 'Original problems for each core pattern.'),
    PracticePath(4, 'All 300', 'Everything, from core patterns to advanced.'),
    PracticePath(added, 'New problems', 'Recently added by Reasonmint.'),
  ];

  static InterviewSprint? sprint(int index) => switch (index) {
    5 => oneWeekInterviewSprint,
    6 => lastDayInterviewSprint,
    7 => faangStyleRoadmap,
    _ => null,
  };

  /// The problems that ship with the app for a path.
  static List<Lesson> builtIn(int index) => switch (index) {
    0 => pilotLessons,
    1 => interviewLessons,
    2 => starter30Lessons,
    3 => blind75Lessons,
    4 => mastery300Lessons,
    added => const [],
    _ => sprint(index)?.lessons ?? const [],
  };
}
