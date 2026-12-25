import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:reasonmint/data/pilot_lessons.dart';
import 'package:reasonmint/features/coaching/reference_runner.dart';
import 'package:reasonmint/features/coaching/session_controller.dart';
import 'package:reasonmint/ui/settings_screen.dart';
import 'package:reasonmint/ui/app_theme.dart';

void main() {
  testWidgets('privacy control asks before clearing local study data', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore();
    store.startOrResume(pilotLessons.first);
    await tester.pumpWidget(
      MaterialApp(
        theme: studyTheme(),
        home: SettingsScreen(store: store),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Data & privacy'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Data & privacy'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Clear local workbook'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Clear local workbook'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy policy'), findsOneWidget);
    await tester.tap(find.text('Clear local workbook'));
    await tester.pumpAndSettle();
    expect(find.text('Clear this device’s workbook?'), findsOneWidget);
    await tester.tap(find.text('Keep workbook'));
    await tester.pumpAndSettle();
    expect(store.sessions, hasLength(1));
    await tester.tap(find.text('Clear local workbook'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear workbook'));
    await tester.pumpAndSettle();
    expect(store.sessions, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await store.close();
  });

  testWidgets('runner settings confirm reachable languages before saving', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore();
    await tester.pumpWidget(
      MaterialApp(
        theme: studyTheme(),
        home: SettingsScreen(
          store: store,
          runnerClientFactory: (address, token) => ReferenceRunnerClient(
            address,
            token: token,
            client: MockClient(
              (request) async => http.Response(
                '{"ready":true,"languages":["python","cpp"],"development_only":true}',
                200,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Code runner'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Code runner'));
    await tester.pumpAndSettle();
    final address = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Runner address',
    );
    await tester.scrollUntilVisible(
      address,
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(address, 'http://127.0.0.1:8766');
    await tester.scrollUntilVisible(
      find.text('Test connection'),
      230,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Test connection'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Connected. Ready: Python, C++.'),
      findsOneWidget,
    );
    expect(find.textContaining('Save this connection'), findsOneWidget);
    expect(store.preferences.runnerAddress, isEmpty);
    await tester.tap(find.text('Save connection'));
    await tester.pumpAndSettle();
    expect(store.preferences.runnerAddress, 'http://127.0.0.1:8766');
    expect(find.textContaining('Save this connection'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await store.close();
  });

  testWidgets('profile, practice targets, and readable size can be saved', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore();
    await tester.pumpWidget(
      MaterialApp(
        theme: studyTheme(),
        home: SettingsScreen(store: store),
      ),
    );

    await tester.tap(find.text('Profile & goals'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Name or nickname'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextField).at(0), 'Ari');
    await tester.scrollUntilVisible(
      find.text('Target role (optional)'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextField).at(1), 'Backend engineer');
    await tester.scrollUntilVisible(
      find.text('4 days'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('4 days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4 days'));
    await tester.scrollUntilVisible(
      find.text('45 min'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('45 min'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('45 min'));
    await tester.scrollUntilVisible(
      find.text('Save profile and goals'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save profile and goals'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Look & practice style'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Look & practice style'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Large'),
      320,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Large'));
    await tester.pumpAndSettle();

    expect(store.preferences.displayName, 'Ari');
    expect(store.preferences.targetRole, 'Backend engineer');
    expect(store.preferences.weeklyGoalDays, 4);
    expect(store.preferences.dailyGoalMinutes, 45);
    expect(store.preferences.textScale, 1.3);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await store.close();
  });
}
