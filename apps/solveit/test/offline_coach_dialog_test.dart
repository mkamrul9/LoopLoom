import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reasonmint/data/pilot_lessons.dart';
import 'package:reasonmint/app.dart';
import 'package:reasonmint/features/coaching/practice_screen.dart';
import 'package:reasonmint/features/coaching/coach_provider.dart';
import 'package:reasonmint/features/coaching/session_controller.dart';
import 'package:reasonmint/ui/app_theme.dart';

class _ReplyCoach implements CoachProvider {
  _ReplyCoach({this.fail = false});
  final bool fail;
  @override
  bool get enabled => true;
  @override
  Future<CoachReview> review(Map<String, Object?> request) async {
    if (fail) {
      throw const CoachUnavailable('AI is unavailable. Try offline review.');
    }
    return const CoachReview(
      outcome: 'needs_clarification',
      feedback: 'Your input-output statement is likely sound for this step.',
      question: 'Which boundary case would you check?',
    );
  }

  @override
  void close() {}
}

void main() {
  testWidgets('Gemini review is optional and never blocks the next step', (
    tester,
  ) async {
    final store = PracticeStore(coach: _ReplyCoach());
    final session = store.startOrResume(pilotLessons.first);
    session.chooseStepCount(5);
    session.submit('I identify the exact input and output.');
    await tester.pumpWidget(
      MaterialApp(
        theme: studyTheme(),
        home: PracticeScreen(session: session, store: store),
      ),
    );
    expect(find.text('Ask Gemini for a second opinion'), findsOneWidget);
    expect(find.byKey(const Key('continue-step')), findsOneWidget);
    await tester.ensureVisible(find.text('Ask Gemini for a second opinion'));
    await tester.tap(find.text('Ask Gemini for a second opinion'));
    await tester.pumpAndSettle();
    expect(find.text('AI coach suggestion'), findsOneWidget);
    expect(find.textContaining('likely sound'), findsWidgets);
    await tester.tap(find.text('I understand'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('continue-step')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await store.close();
  });

  testWidgets('AI failure is visible and the in-app coach stays available', (
    tester,
  ) async {
    final store = PracticeStore(coach: _ReplyCoach(fail: true));
    final session = store.startOrResume(pilotLessons.first);
    session.chooseStepCount(5);
    session.submit('I identify the exact input and output.');
    await tester.pumpWidget(
      MaterialApp(
        theme: studyTheme(),
        home: PracticeScreen(session: session, store: store),
      ),
    );
    await tester.ensureVisible(find.text('Ask Gemini for a second opinion'));
    await tester.tap(find.text('Ask Gemini for a second opinion'));
    await tester.pumpAndSettle();
    expect(find.text('AI coach unavailable'), findsOneWidget);
    await tester.tap(find.text('I understand'));
    await tester.pumpAndSettle();
    expect(find.text('Your coach'), findsOneWidget);
    expect(find.byKey(const Key('continue-step')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await store.close();
  });

  testWidgets('one primary step action appears at each stage', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore();
    final session = store.startOrResume(pilotLessons.first);
    session.chooseStepCount(5);
    await tester.pumpWidget(
      MaterialApp(
        theme: studyTheme(),
        home: PracticeScreen(session: session, store: store),
      ),
    );
    expect(find.text('Check my answer'), findsOneWidget);
    expect(find.text('Your coach'), findsNothing);
    expect(find.byKey(const Key('continue-step')), findsNothing);
    await tester.enterText(
      find.byType(TextField).first,
      'The input is a list and I need to return the requested result.',
    );
    await tester.pumpAndSettle();
    expect(session.reasoningDraft, isNotEmpty);
    await tester.scrollUntilVisible(
      find.text('Check my answer'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Check my answer'));
    await tester.pumpAndSettle();
    expect(find.text('Check my answer'), findsNothing);
    expect(find.text('Your coach'), findsOneWidget);
    expect(find.byKey(const Key('continue-step')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('continue-step')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('continue-step')));
    await tester.pumpAndSettle();
    expect(session.stage.index, 1);
    await tester.pumpWidget(const SizedBox());
    await store.close();
  });

  testWidgets(
    'phone Home shows its primary practice action without scrolling',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(ReasonmintApp(store: PracticeStore()));
      await tester.pumpAndSettle();
      final action = find.byKey(const Key('start-next'));
      expect(action, findsOneWidget);
      expect(tester.getBottomLeft(action).dy, lessThan(760));
    },
  );

  testWidgets(
    'example walkthrough opens visibly and can be dismissed on a phone',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = PracticeStore();
      final session = store.startOrResume(pilotLessons.first);
      session.chooseStepCount(5);
      session.submit('I will describe the input and output first.');
      await tester.pumpWidget(
        MaterialApp(
          theme: studyTheme(),
          home: PracticeScreen(session: session, store: store),
        ),
      );

      await tester.scrollUntilVisible(
        find.text('Need more help?'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Need more help?'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Walk through example'));
      await tester.pumpAndSettle();
      expect(find.text('Walk through the example'), findsOneWidget);
      expect(find.text('I understand'), findsOneWidget);
      expect(find.textContaining('Dry run'), findsWidgets);
      await tester.tap(find.text('I understand'));
      await tester.pumpAndSettle();
      expect(find.text('I understand'), findsNothing);
      expect(session.offlineGuidance, 1);

      await tester.pumpWidget(const SizedBox());
      await store.close();
    },
  );
  testWidgets('explanation opens over practice and can be reopened', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore();
    final session = store.startOrResume(pilotLessons.first);
    session.chooseStepCount(5);
    session.submit('I will describe the input and output first.');
    await tester.pumpWidget(
      MaterialApp(
        theme: studyTheme(),
        home: PracticeScreen(session: session, store: store),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Need more help?'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Need more help?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reveal explanation'));
    await tester.pumpAndSettle();
    expect(find.text('Reveal the explanation?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Reveal explanation'));
    await tester.pumpAndSettle();
    expect(find.text('Solution explanation'), findsOneWidget);
    expect(find.text('I understand'), findsOneWidget);
    await tester.tap(find.text('I understand'));
    await tester.pumpAndSettle();
    expect(session.solutionRevealed, isTrue);
    await tester.tap(find.text('Need more help?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View explanation'));
    await tester.pumpAndSettle();
    expect(find.text('Solution explanation'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await store.close();
  });
}
