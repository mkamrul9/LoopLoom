import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reasonmint/app.dart';
import 'package:reasonmint/data/mastery300_curriculum.dart';
import 'package:reasonmint/domain/lesson.dart';
import 'package:reasonmint/features/coaching/session_controller.dart';
import 'package:reasonmint/features/patterns/dry_run.dart';
import 'package:reasonmint/features/patterns/pattern_library.dart';
import 'package:reasonmint/ui/app_theme.dart';

void main() {
  test('the standalone learning curriculum covers its own families', () {
    expect(patternLessons.length, patternLearningFamilies.length);
    expect(
      patternLessons.map((lesson) => lesson.category).toSet(),
      patternLearningFamilies.toSet(),
    );
    expect(
      patternLessons.map((lesson) => lesson.title).toSet().length,
      patternLessons.length,
    );
    expect(
      patternTemplates.keys.toSet(),
      patternLessons.map((lesson) => lesson.title).toSet(),
    );
    for (final lesson in patternLessons) {
      expect(lesson.recognize, isNotEmpty);
      expect(lesson.softwareUse, isNotEmpty);
      expect(lesson.code.keys.toSet(), CodeLanguage.values.toSet());
      expect(
        patternTemplates[lesson.title]!.keys.toSet(),
        CodeLanguage.values.toSet(),
      );
    }
  });

  test('optional practice links resolve in the shared problem catalog', () {
    final slugs = mastery300Entries.map((entry) => entry.slug).toSet();
    for (final lesson in patternLessons) {
      expect(slugs, contains(lesson.problemSlug));
    }
  });

  test('every dry run stays on stage and matches its code', () {
    for (final lesson in patternLessons) {
      final run = lesson.dryRun();
      final code = lesson.code[CodeLanguage.python]!.split('\n');
      expect(run.steps.length, inInclusiveRange(6, 16), reason: lesson.title);
      for (final step in run.steps) {
        final where = '${lesson.title}: ${step.title}';
        expect(step.note, isNotEmpty, reason: where);
        for (final part in step.code) {
          expect(
            // The trie has two functions that begin the same way.
            code.where((line) => line.contains(part)).toSet(),
            hasLength(1),
            reason: '$where: $part',
          );
        }
        for (final actor in step.actors.values) {
          final reason = '$where: ${actor.id}';
          final wide = actor.look == Look.text ? 0 : actor.w / 2;
          final tall = actor.look == Look.text ? 7 : actor.h / 2;
          expect(actor.x - wide, greaterThanOrEqualTo(0), reason: reason);
          expect(
            actor.x + wide,
            lessThanOrEqualTo(DryRun.width),
            reason: reason,
          );
          expect(actor.y - tall, greaterThanOrEqualTo(0), reason: reason);
          expect(actor.y + tall, lessThanOrEqualTo(run.height), reason: reason);
        }
        for (final link in step.links.values) {
          expect(step.actors.keys, containsAll([link.a, link.b]));
        }
      }
    }
  });

  test('dry runs reach the right answers', () {
    const answers = {
      'Hash map lookup': 'Return [2, 3]',
      'Two pointers': '4 + 7 = 11',
      'Sliding window': 'Best average: 3',
      'Binary search': 'Found 9 at index 4',
      'Graph traversal': 'A, B, C, D, E',
      'Dynamic programming': '8 ways to reach stair 5',
      'Reverse a linked list': '3 → 2 → 1 → null',
      'Monotonic stack': '[1, 2, 1, 0]',
      'Tree recursion': '3 levels deep',
      'Prefix trie': 'only a prefix',
      'Choose, explore, undo': 'All 8 subsets',
      'Keep the top k': 'The 3rd largest is 3',
      'Topological order': 'All 4 tasks',
      'Grid state table': '6 ways to reach the end',
      'Farthest reachable point': 'Yes, the end can be reached',
      'Merge overlapping intervals': '[1, 6] and [8, 10]',
      'XOR cancellation': '2 is the number without a pair',
      'Integer square root': 'The answer is 3',
    };
    for (final lesson in patternLessons) {
      final end = lesson.dryRun().steps.last;
      expect('${end.title} ${end.note}', contains(answers[lesson.title]!));
    }
  });

  testWidgets('every pattern animates on a small phone and in dark mode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final (i, lesson) in patternLessons.indexed) {
      final steps = lesson.dryRun().steps;
      await tester.pumpWidget(
        MaterialApp(
          theme: studyTheme(i.isEven ? Brightness.light : Brightness.dark),
          home: PatternLessonScreen(
            key: ValueKey(lesson.category),
            lesson: lesson,
          ),
        ),
      );
      await tester.tap(find.text('Dry run'));
      await tester.pumpAndSettle();
      expect(find.text('Try a related problem'), findsNothing);
      expect(find.byKey(const Key('dry-run-stage')), findsOneWidget);
      expect(find.text(steps.first.note), findsOneWidget);
      for (final step in steps.skip(1)) {
        await tester.tap(find.byTooltip('Next step'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(find.text(step.note), findsOneWidget, reason: lesson.category);
      }
      await tester.tap(find.byTooltip('Previous step'));
      await tester.pumpAndSettle();
      expect(find.text(steps[steps.length - 2].note), findsOneWidget);
      expect(tester.takeException(), isNull, reason: lesson.category);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('phone learner can follow a dry run and open practice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore();
    await tester.pumpWidget(ReasonmintApp(store: store));
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hash map lookup'));
    await tester.pumpAndSettle();
    expect(find.text('How to recognize it'), findsOneWidget);
    await tester.tap(find.text('Dry run'));
    await tester.pumpAndSettle();
    expect(find.text('Four numbers and an empty map'), findsOneWidget);
    await tester.tap(find.byTooltip('Next step'));
    await tester.pumpAndSettle();
    expect(find.text('Look at 3'), findsOneWidget);
    expect(find.text('need = target - value'), findsOneWidget);
    await tester.ensureVisible(find.text('Show all code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show all code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('def two_sum'), findsOneWidget);
    await tester.tap(find.text('Code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TypeScript'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Map<number, number>'), findsOneWidget);
    expect(find.text('Reusable template'), findsOneWidget);
    expect(find.text('Copy code'), findsOneWidget);
    await tester.tap(find.text('Worked code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('function twoSum'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Try a related problem'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Try a related problem'));
    await tester.pumpAndSettle();
    expect(find.text('The supply pair'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await store.close();
  });

  testWidgets('dry run plays by itself, pauses, scrubs, and replays', (
    tester,
  ) async {
    final lesson = patternLessons.first;
    final steps = lesson.dryRun().steps;
    await tester.pumpWidget(
      MaterialApp(home: PatternLessonScreen(lesson: lesson)),
    );
    await tester.scrollUntilVisible(
      find.text('Watch it run'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Watch it run'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watch it run'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text(steps.first.title), findsOneWidget);
    var waited = 0;
    while (find.text(steps[2].title).evaluate().isEmpty && waited++ < 400) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 20));
    expect(find.text(steps[2].title), findsOneWidget);

    final track = tester.getRect(find.byType(Slider));
    await tester.tapAt(track.centerRight - const Offset(20, 0));
    await tester.pumpAndSettle();
    expect(find.text(steps.last.title), findsOneWidget);
    await tester.tap(find.text('Replay'));
    await tester.pump();
    expect(find.text(steps.first.title), findsOneWidget);
    await tester.tap(find.byTooltip('Change speed'));
    await tester.pump();
    expect(find.text('1.5×'), findsOneWidget);
    waited = 0;
    while (find.text('Replay').evaluate().isEmpty && waited++ < 2000) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text(steps.last.title), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('dry run skips the motion when the device asks for less', (
    tester,
  ) async {
    final lesson = patternLessons.first;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: PatternLessonScreen(lesson: lesson),
      ),
    );
    await tester.tap(find.text('Dry run'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next step'));
    await tester.pump();
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('pattern search finds a later family and can be cleared', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: const PatternLibrary()),
        ),
      ),
    );
    await tester.enterText(find.byKey(const Key('pattern-search')), 'bit');
    await tester.pumpAndSettle();
    expect(find.text('XOR cancellation'), findsOneWidget);
    expect(find.text('Hash map lookup'), findsNothing);
    await tester.tap(find.byTooltip('Clear pattern search'));
    await tester.pumpAndSettle();
    expect(find.text('Hash map lookup'), findsOneWidget);
  });
}
