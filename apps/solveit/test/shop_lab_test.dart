import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reasonmint/app.dart';
import 'package:reasonmint/data/catalog.dart';
import 'package:reasonmint/data/pilot_lessons.dart';
import 'package:reasonmint/data/session_repository.dart';
import 'package:reasonmint/features/catalog/catalog_controller.dart';
import 'package:reasonmint/features/coaching/session_controller.dart';
import 'package:reasonmint/features/essentials/shop_lab.dart';

void main() {
  test('lab choices and related lesson links are complete', () {
    expect(shopLabSteps.length, 9);
    expect(shopLabSteps.map((step) => step.id).toSet().length, 9);
    expect(shopLabSteps.map((step) => step.area).toSet(), {
      'Database',
      'Backend',
      'Frontend',
    });
    for (final step in shopLabSteps) {
      expect(step.options.length, 3);
      expect(step.feedback.length, step.options.length);
      expect(step.correct, inInclusiveRange(0, step.options.length - 1));
      expect(step.lessonId, isNotEmpty);
    }
  });

  testWidgets('phone learner receives feedback and resumes the next decision', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = MemorySessionRepository();
    final store = await PracticeStore.load(
      repository,
      pilotLessons,
      catalog: CatalogController(initial: Catalog(hidden: const {})),
    );
    await tester.pumpWidget(ReasonmintApp(store: store));
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Courses'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('open-shop-lab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-shop-lab')));
    await tester.pumpAndSettle();
    expect(find.text('Model customer orders'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('lab-choice-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lab-choice-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lab-feedback')), findsOneWidget);
    expect(
      store.preferences.completedEssentialsLessonIds,
      isNot(contains(shopLabSteps.first.id)),
    );
    await tester.ensureVisible(find.byKey(const Key('lab-choice-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lab-choice-1')));
    await tester.pumpAndSettle();
    expect(
      store.preferences.completedEssentialsLessonIds,
      contains(shopLabSteps.first.id),
    );
    await tester.ensureVisible(find.byKey(const Key('lab-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lab-next')));
    await tester.pumpAndSettle();
    expect(find.text('Protect product stock'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await store.close();
    final restored = await PracticeStore.load(
      repository,
      pilotLessons,
      catalog: CatalogController(initial: Catalog(hidden: const {})),
    );
    expect(
      restored.preferences.completedEssentialsLessonIds,
      contains(shopLabSteps.first.id),
    );
    await restored.close();
  });
}
