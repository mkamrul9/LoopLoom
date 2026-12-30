import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:reasonmint/app.dart';
import 'package:reasonmint/data/catalog.dart';
import 'package:reasonmint/data/pilot_lessons.dart';
import 'package:reasonmint/data/session_repository.dart';
import 'package:reasonmint/features/catalog/catalog_controller.dart';
import 'package:reasonmint/features/coaching/session_controller.dart';
import 'package:reasonmint/features/essentials/engineering_course.dart';
import 'package:reasonmint/features/essentials/essentials_catalog.dart';
import 'package:reasonmint/features/essentials/sql_course.dart';

CatalogController _allVisible() =>
    CatalogController(initial: Catalog(hidden: const {}));

void main() {
  test('three distinct courses have complete lesson data', () {
    expect(essentialsCourses.map((course) => course.id).toSet(), {
      'sql',
      'backend',
      'frontend',
    });
    expect(backendLessons.length, 16);
    expect(frontendLessons.length, 16);
    final allIds = essentialsCourses
        .expand((course) => course.lessons.map((lesson) => lesson.id))
        .toList();
    expect(allIds.toSet().length, allIds.length);
    for (final course in essentialsCourses) {
      for (final unit in course.units) {
        expect(
          course.lessons.where((lesson) => lesson.unit == unit),
          isNotEmpty,
        );
      }
    }
    for (final lesson in [...backendLessons, ...frontendLessons]) {
      for (final value in [
        lesson.concept,
        lesson.why,
        lesson.when,
        lesson.how,
        lesson.code,
        lesson.result,
        lesson.application,
        lesson.appCode,
        lesson.alternative,
        lesson.pitfall,
        lesson.check,
        lesson.answer,
      ]) {
        expect(value, isNotEmpty, reason: lesson.id);
      }
    }
  });

  test('SQL course has complete, coherent lesson data', () {
    expect(sqlLessons.length, 21);
    expect(
      sqlLessons.map((lesson) => lesson.id).toSet().length,
      sqlLessons.length,
    );
    for (final unit in sqlCourseUnits) {
      expect(sqlLessons.where((lesson) => lesson.unit == unit), isNotEmpty);
    }
    for (final lesson in sqlLessons) {
      expect(lesson.concept, isNotEmpty);
      expect(lesson.why, isNotEmpty);
      expect(lesson.when, isNotEmpty);
      expect(lesson.operation, isNotEmpty);
      expect(lesson.sql, isNotEmpty);
      expect(lesson.application, isNotEmpty);
      expect(lesson.appCode, isNotEmpty);
      expect(lesson.alternative, isNotEmpty);
      expect(lesson.pitfall, isNotEmpty);
      expect(lesson.check, isNotEmpty);
      expect(lesson.answer, isNotEmpty);
    }
  });

  test('lesson progress survives local preference restore', () async {
    final repository = MemorySessionRepository();
    final store = await PracticeStore.load(repository, pilotLessons);
    for (final id in [
      sqlLessons.first.id,
      backendLessons.first.id,
      frontendLessons.first.id,
    ]) {
      await store.setEssentialsLessonComplete(id, true);
    }
    await store.saveEssentialsResponse(
      sqlLessons.first.id,
      'The orders table stores user_id.',
    );
    await store.close();
    final restored = await PracticeStore.load(repository, pilotLessons);
    expect(
      restored.preferences.completedEssentialsLessonIds,
      contains(sqlLessons.first.id),
    );
    expect(
      restored.preferences.essentialsResponses[sqlLessons.first.id],
      'The orders table stores user_id.',
    );
    expect(
      restored.preferences.completedEssentialsLessonIds,
      containsAll([backendLessons.first.id, frontendLessons.first.id]),
    );
    await restored.setEssentialsLessonComplete(sqlLessons.first.id, false);
    expect(
      restored.preferences.completedEssentialsLessonIds,
      isNot(contains(sqlLessons.first.id)),
    );
    await restored.close();
  });

  testWidgets('phone learner can open, animate, and complete a SQL lesson', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore(catalog: _allVisible());
    await tester.pumpWidget(ReasonmintApp(store: store));
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Courses'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('start-course-sql')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('start-course-sql')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-course-sql')));
    await tester.pumpAndSettle();
    expect(find.text(sqlLessons.first.concept), findsOneWidget);
    await tester.tap(find.text('Watch it run'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('dry-run-stage')), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('One table for people'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('An order stores only the 7'), findsOneWidget);
    // Leaving the animation stops it.
    await tester.tap(find.text('In software'));
    await tester.pumpAndSettle();
    expect(find.text(sqlLessons.first.application), findsOneWidget);
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('essentials-response')),
      'Orders hold the user id so each order can link to its owner.',
    );
    await tester.tap(find.text('Save and compare'));
    await tester.pumpAndSettle();
    expect(
      store.preferences.essentialsResponses[sqlLessons.first.id],
      isNotEmpty,
    );
    expect(find.text(sqlLessons.first.answer), findsOneWidget);
    await tester.ensureVisible(find.text('Mark reviewed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark reviewed'));
    await tester.pumpAndSettle();
    expect(
      store.preferences.completedEssentialsLessonIds,
      contains(sqlLessons.first.id),
    );
    await tester.ensureVisible(find.text('Next: ${sqlLessons[1].title}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next: ${sqlLessons[1].title}'));
    await tester.pumpAndSettle();
    expect(find.text(sqlLessons[1].concept), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await store.close();
  });

  testWidgets('backend syllabus opens a lesson and saves its completion', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore(catalog: _allVisible());
    await tester.pumpWidget(ReasonmintApp(store: store));
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Courses'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('view-course-backend')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('view-course-backend')));
    await tester.pumpAndSettle();
    expect(find.text('Backend Engineering'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(Key('essentials-lesson-${backendLessons.first.id}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(Key('essentials-lesson-${backendLessons.first.id}')),
    );
    await tester.pumpAndSettle();
    expect(find.text(backendLessons.first.concept), findsOneWidget);
    await tester.tap(find.text('Code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('function handle'), findsOneWidget);
    await tester.tap(find.text('Watch'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next step'));
    await tester.pumpAndSettle();
    expect(find.text('The browser sends a request'), findsOneWidget);
    await tester.ensureVisible(find.text('Check'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip writing and reveal example answer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mark reviewed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark reviewed'));
    await tester.pumpAndSettle();
    expect(
      store.preferences.completedEssentialsLessonIds,
      contains(backendLessons.first.id),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await store.close();
  });

  testWidgets('frontend lesson deep link opens the independent course', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore(catalog: _allVisible());
    await tester.pumpWidget(
      ReasonmintApp(
        store: store,
        initialLocation:
            '/essentials/engineering/frontend/${frontendLessons.first.id}',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(frontendLessons.first.concept), findsOneWidget);
    await tester.ensureVisible(find.text('In software'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In software'));
    await tester.pumpAndSettle();
    expect(find.text(frontendLessons.first.application), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await store.close();
  });

  testWidgets('changing the lesson address changes the animation too', (
    tester,
  ) async {
    final store = PracticeStore(catalog: _allVisible());
    await tester.pumpWidget(
      ReasonmintApp(store: store, initialLocation: '/essentials/sql/joins'),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.text('Watch'));
    GoRouter.of(context).go('/essentials/sql/exists');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watch'));
    await tester.pumpAndSettle();
    expect(find.text('Who has ordered anything?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await store.close();
  });

  testWidgets('Essentials navigation fits a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore(catalog: _allVisible());
    await tester.pumpWidget(ReasonmintApp(store: store));
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Courses'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('start-course-sql')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await store.close();
  });
}
