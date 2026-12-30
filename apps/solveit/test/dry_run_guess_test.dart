import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reasonmint/data/lesson_catalog.dart';
import 'package:reasonmint/data/catalog.dart';
import 'package:reasonmint/domain/lesson.dart';
import 'package:reasonmint/domain/trace_script.dart';
import 'package:reasonmint/features/coaching/practice_screen.dart';
import 'package:reasonmint/features/coaching/session_controller.dart';
import 'package:reasonmint/features/catalog/catalog_controller.dart';
import 'package:reasonmint/features/patterns/dry_run.dart';
import 'package:reasonmint/features/patterns/pattern_library.dart';
import 'package:reasonmint/features/patterns/trace_run.dart';
import 'package:reasonmint/ui/app_theme.dart';

import 'catalog_test.dart' show added;

void main() {
  test('guesses offer the right step among different ones', () {
    var checked = 0;
    for (final lesson in patternLessons) {
      final player = DryRunPlayer(lesson.dryRun(), const TestVSync());
      if (player.canGuess) {
        player.setGuessing(true);
        while (!player.atEnd) {
          player.next();
          expect(player.asking, isTrue);
          final answer = player.run.steps[player.index + 1].title;
          final choices = player.choices;
          expect(choices, contains(answer), reason: lesson.title);
          expect(choices.toSet().length, choices.length);
          expect(choices.length, inInclusiveRange(2, 3));
          player.guess(checked.isEven ? answer : choices.last);
          checked++;
        }
        expect(player.asked, player.last);
        expect(player.right, inInclusiveRange(player.last ~/ 2, player.last));
        player.play();
        expect((player.index, player.asked), (0, 0));
      }
      player.dispose();
    }
    expect(checked, greaterThan(60));
  });

  test('written dry runs report what to fix', () {
    List<String> problems(String text) => TraceScript.read(text).problems;
    expect(TraceScript.read('').script, isNull);
    expect(problems(''), isEmpty);
    expect(problems('Start | go').single, contains('row:'));
    expect(problems('row: 1\nStart | go').single, contains('two steps'));
    expect(problems('row: 1, 2\nA\nB | b').single, startsWith('Line 2'));
    expect(
      problems('row: 1, 2\nA | a | i=5\nB | b').single,
      contains('positions 0 to 1'),
    );
    expect(problems('row: 12345\nA | a\nB | b').single, contains('4 char'));
    final script = TraceScript.read(
      'goal: g\nrow: 1, 2\nA | a | i=0 j=1 off=0 | s\nB | b | done=0,1',
    ).script!;
    expect(script.steps.first.pointers, {'i': 0, 'j': 1});
    expect(script.steps.last.done, {0, 1});
    final run = traceRun(script);
    expect(run.steps.map((step) => step.title), ['A', 'B']);
  });

  test('every built-in problem maps to a sensible animation or none', () {
    final missing = {
      for (final lesson in allLessons)
        if (dryRunFor(lesson) == null) lesson.pattern,
    };
    expect(missing, {'Matrix', 'Prefix and suffix products'});
    expect(
      patternLessonFor('Linked lists · fast and slow pointers')!.category,
      'Linked lists',
    );
    expect(patternLessonFor('Trees')!.category, 'Trees');
  });

  testWidgets('a learner can watch, guess, and choose the step count', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = PracticeStore(
      catalog: CatalogController(
        initial: Catalog(defaultSteps: 5).withProblem(added),
      ),
    );
    final session = store.startOrResume(store.catalog.lesson(added.id)!);
    await tester.pumpWidget(
      MaterialApp(
        theme: studyTheme(),
        home: PracticeScreen(session: session, store: store),
      ),
    );
    await tester.pumpAndSettle();
    expect(session.stepCount, 5);
    expect(session.draft, contains('def solve'));
    await tester.ensureVisible(find.byKey(const Key('watch-dry-run')));
    await tester.tap(find.byKey(const Key('watch-dry-run')));
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 3'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    final notes = session.messages.where(
      (message) => message.text.contains('watched the dry run'),
    );
    expect(notes.length, 1);
    await tester.ensureVisible(find.text('3 steps'));
    await tester.tap(find.text('3 steps'));
    await tester.pumpAndSettle();
    expect(session.stepCount, 3);
    // The next problem starts the way this one did.
    session.submit('A sorted list and a gap go in. True or false comes out.');
    final next = store.startOrResume(allLessons.first);
    expect(store.stepsFor(next), 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guess mode hides the answer until a choice is made', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final lesson = patternLessons.firstWhere(
      (lesson) => lesson.category == 'Two pointers',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: studyTheme(),
        home: PatternLessonScreen(lesson: lesson),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dry run'));
    await tester.pumpAndSettle();
    final guess = find.byKey(const Key('guess-steps'));
    await tester.ensureVisible(guess);
    await tester.pumpAndSettle();
    await tester.tap(guess);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next step').last);
    await tester.pumpAndSettle();
    expect(find.text('What happens next?'), findsOneWidget);
    // The run may already have played a little before the switch to guessing.
    final place = tester.widget<Text>(find.textContaining('Step ').first).data!;
    final index = int.parse(place.split(' ')[1]);
    final answer = find.widgetWithText(
      OutlinedButton,
      lesson.dryRun().steps[index].title,
    );
    await tester.ensureVisible(answer);
    await tester.tap(answer);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('guess-result')), findsOneWidget);
    expect(find.textContaining('1 of 1 right'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('language list has a starter for new problems', () {
    final lesson = Catalog().withProblem(added).lesson(added.id)!;
    for (final language in CodeLanguage.values) {
      expect(lesson.starters[language], contains('solve'));
    }
  });
}
