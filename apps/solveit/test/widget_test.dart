import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reasonmint/app.dart';
import 'package:reasonmint/data/pilot_lessons.dart';
import 'package:reasonmint/data/interview_lessons.dart';
import 'package:reasonmint/data/code_specs.dart';
import 'package:reasonmint/data/mastery300_curriculum.dart';
import 'package:reasonmint/data/sprint_references.dart';
import 'package:reasonmint/features/coaching/practice_screen.dart';
import 'package:reasonmint/features/coaching/session_controller.dart';
import 'package:reasonmint/domain/learner_preferences.dart';
import 'package:reasonmint/domain/lesson.dart';

Future<void> _openPath(WidgetTester tester, int track) async {
  await tester.tap(find.text('Practice').last);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('change-path')));
  await tester.pumpAndSettle();
  final path = find.byKey(Key('path-$track'));
  await tester.scrollUntilVisible(
    path,
    120,
    scrollable: find
        .descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
  await tester.tap(path);
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('phone roadmap filters to problems with code and cases', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ReasonmintApp(store: PracticeStore()));
    await _openPath(tester, 4);
    final available = mastery300Entries
        .where(
          (entry) =>
              codeSpecs.containsKey(entry.lesson.id) &&
              sprintReferences.containsKey(entry.lesson.id),
        )
        .length;
    await _tapVisible(tester, find.byKey(const Key('toggle-filters')));
    await _tapVisible(tester, find.byKey(const Key('code-ready-filter')));
    expect(find.textContaining('$available of 300 problems'), findsOneWidget);
    await tester.ensureVisible(find.byType(TextField).first);
    await tester.enterText(find.byType(TextField).first, 'Ransom Note');
    await tester.pumpAndSettle();
    expect(find.textContaining('1 of 300 problems'), findsOneWidget);
    expect(find.textContaining('Test cases'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'an older saved question does not override current checkpoint guidance',
    (tester) async {
      final store = PracticeStore();
      final original = store.startOrResume(interviewLessons.first);
      for (var i = 0; i < 3; i++) {
        original.submit('Reasoning');
        original.advanceAfterSelfCheck();
      }
      final snapshot = original.toJson();
      snapshot.remove(
        'stepCount',
      ); // Simulate a record saved before path choice.
      final messages = snapshot['messages'] as List;
      (messages.last as Map)['text'] = 'Obsolete code execution instruction';
      final restored = SessionController.restore(
        interviewLessons.first,
        snapshot,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: PracticeScreen(session: restored, store: store),
        ),
      );
      expect(find.text('Obsolete code execution instruction'), findsNothing);
      expect(find.text(interviewLessons.first.questions[3]), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      restored.dispose();
      await store.close();
    },
  );
  testWidgets('roadmap progress counts only its own track', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore();
    for (final lesson in [pilotLessons.first, interviewLessons.first]) {
      final session = store.startOrResume(lesson);
      for (var i = 0; i < 5; i++) {
        session.submit(i == 3 ? 'my implementation' : 'my reasoning');
        session.advanceAfterSelfCheck();
      }
    }
    await tester.pumpWidget(ReasonmintApp(store: store));
    await _openPath(tester, 1);
    expect(find.textContaining('1 of 27 done'), findsOneWidget);
    await _openPath(tester, 0);
    expect(find.textContaining('1 of 3 done'), findsOneWidget);
  });
  testWidgets('phone opens FAANG-style roadmap and keeps its selection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore();
    await tester.pumpWidget(ReasonmintApp(store: store));
    await _openPath(tester, 7);
    expect(find.text('Big-tech prep'), findsOneWidget);
    expect(find.text('Block 1 · Arrays & hashing'), findsOneWidget);
    expect(store.preferences.selectedTrack, 7);
    expect(tester.takeException(), isNull);
  });
  testWidgets('phone backup review restores only after the restore action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final source = PracticeStore();
    source
        .startOrResume(pilotLessons.first)
        .saveReasoningDraft('Recover this draft');
    final backup = source.exportBackup();
    final target = PracticeStore();
    await tester.pumpWidget(ReasonmintApp(store: target));
    await tester.tap(find.byTooltip('Profile & settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Data & privacy'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Data & privacy'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Open workbook backup'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Open workbook backup'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), backup);
    await tester.ensureVisible(find.text('Review backup'));
    await tester.tap(find.text('Review backup'));
    await tester.pumpAndSettle();
    expect(target.sessions, isEmpty);
    await tester.ensureVisible(find.text('Restore workbook'));
    await tester.tap(find.text('Restore workbook'));
    await tester.pumpAndSettle();
    expect(target.sessions.single.reasoningDraft, 'Recover this draft');
    expect(find.textContaining('1 attempts restored.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await source.close();
  });
  testWidgets('phone layout opens an honest guided session', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ReasonmintApp(store: PracticeStore()));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const Key('start-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-next')));
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 3'), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('change-steps')));
    expect(find.text('Step 1 of 5'), findsOneWidget);
    expect(find.text('The problem'), findsOneWidget);
    expect(find.text('Check my answer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text remains usable in home and guided practice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore()
      ..preferences = const LearnerPreferences(textScale: 1.3);
    await tester.pumpWidget(ReasonmintApp(store: store));
    final homeException = tester.takeException();
    if (homeException is FlutterError) {
      debugPrint(homeException.toStringDeep());
    }
    expect(homeException, isNull);
    await tester.ensureVisible(find.byKey(const Key('start-next')));
    await tester.tap(find.byKey(const Key('start-next')));
    await tester.pumpAndSettle();
    expect(find.text('The problem'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await store.close();
  });

  testWidgets('wide layout shows roadmaps and real empty history', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ReasonmintApp(store: PracticeStore()));
    expect(find.byType(NavigationRail), findsOneWidget);
    await _openPath(tester, 1);
    expect(find.text('Intermediate'), findsOneWidget);
    await _openPath(tester, 0);
    expect(find.text('Warm-ups'), findsOneWidget);
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing here yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('answers in the short setup change the next problem', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore();
    await tester.pumpWidget(ReasonmintApp(store: store));
    expect(find.text('Contains Duplicate'), findsOneWidget);
    await _tapVisible(tester, find.text('Find my path'));
    await tester.tap(find.text('I’m new to this'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Start with Starter 30'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await _tapVisible(tester, find.text('Start with Starter 30'));
    expect(store.preferences.selectedTrack, 2);
    expect(find.text('Contains Duplicate'), findsNothing);
    expect(find.text('The supply pair'), findsOneWidget);
    // A change from another device shows up too.
    await store.updatePreferences(store.preferences.copyWith(selectedTrack: 3));
    await tester.pumpAndSettle();
    expect(find.text('Contains Duplicate'), findsOneWidget);
  });

  testWidgets('starter roadmap includes all thirty available lessons', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ReasonmintApp(store: PracticeStore()));
    await _openPath(tester, 2);
    expect(find.text('Starter 30'), findsOneWidget);
    expect(find.textContaining('0 of 30 done'), findsOneWidget);
    expect(find.text('The supply pair'), findsOneWidget);
  });

  testWidgets('phone settings update coaching pace and default language', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore();
    await tester.pumpWidget(ReasonmintApp(store: store));
    await tester.tap(find.byTooltip('Profile & settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Look & practice style'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Beginner'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Beginner'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beginner'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('TypeScript'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TypeScript'));
    await tester.pumpAndSettle();
    expect(store.preferences.pace, CoachingPace.beginner);
    expect(store.preferences.preferredLanguage, CodeLanguage.typescript);
    expect(tester.takeException(), isNull);
    await store.close();
  });

  testWidgets('Blind 75 roadmap opens its phase and pattern groups', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ReasonmintApp(store: PracticeStore()));
    await tester.tap(find.text('Practice'));
    await tester.pumpAndSettle();
    expect(find.textContaining('0 of 75 done'), findsOneWidget);
    expect(find.text('Phase 1 · Sequences and search'), findsOneWidget);
    await tester.ensureVisible(find.text('Array scans & hashing'));
    await tester.tap(find.text('Array scans & hashing'));
    await tester.pumpAndSettle();
    expect(find.text('Contains Duplicate'), findsOneWidget);
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Container With Most Water');
    await tester.pumpAndSettle();
    expect(find.textContaining('1 of 75 problems'), findsOneWidget);
    expect(find.text('Container With Most Water'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mastery 300 opens its searchable guided problem path', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ReasonmintApp(store: PracticeStore()));
    await _openPath(tester, 4);
    expect(find.text('All 300'), findsOneWidget);
    expect(find.textContaining('0 of 300 done'), findsOneWidget);
    expect(find.text('300 of 300 problems'), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('toggle-filters')));
    await _tapVisible(tester, find.text('Core 150'));
    expect(find.textContaining('150 of 150 problems'), findsOneWidget);
    await _tapVisible(tester, find.text('Breadth 250'));
    expect(find.textContaining('250 of 250 problems'), findsOneWidget);
    await _tapVisible(tester, find.text('Breadth 250'));
    await tester.ensureVisible(find.byType(TextField).first);
    await tester.enterText(find.byType(TextField).first, 'Ransom Note');
    await tester.pumpAndSettle();
    expect(find.textContaining('1 of 300 problems'), findsOneWidget);
    expect(find.text('Ransom Note'), findsNWidgets(2));
    await tester.ensureVisible(find.text('Ransom Note').last);
    await tester.tap(find.text('Ransom Note').last);
    await tester.pumpAndSettle();
    expect(find.text('Open official problem statement'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('focus view hides context without losing the reasoning draft', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ReasonmintApp(store: PracticeStore()));
    await tester.ensureVisible(find.byKey(const Key('start-next')));
    await tester.tap(find.byKey(const Key('start-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Focus'));
    await tester.pumpAndSettle();
    expect(find.text('Problem & examples'), findsOneWidget);
    expect(find.text('The problem'), findsNothing);
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(
      find.byType(TextField),
      'I will compare the alternatives.',
    );
    await tester.tap(find.byTooltip('Show the problem'));
    await tester.pumpAndSettle();
    expect(find.text('The problem'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'I will compare the alternatives.',
    );
    expect(tester.takeException(), isNull);
  });
}
