import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reasonmint/data/blind75_curriculum.dart';
import 'package:reasonmint/data/catalog.dart';
import 'package:reasonmint/features/account/account_controller.dart';
import 'package:reasonmint/features/account/account_service.dart';
import 'package:reasonmint/features/account/cloud_store.dart';
import 'package:reasonmint/features/admin/admin_controller.dart';
import 'package:reasonmint/features/admin/admin_screen.dart';
import 'package:reasonmint/features/catalog/catalog_controller.dart';
import 'package:reasonmint/features/catalog/catalog_service.dart';
import 'package:reasonmint/features/coaching/session_controller.dart';
import 'package:reasonmint/ui/app_theme.dart';

import 'catalog_test.dart' show added;

/// Behaves like the server: numbers must go up by one.
class FakeCatalog implements CatalogAdmin {
  CatalogDraft? draft;
  final versions = <PublishedCatalog>[];
  bool admin = true, offline = false;

  void _check() {
    if (offline) throw StateError('offline');
  }

  @override
  Future<bool> isAdmin(String userId) async => admin;

  @override
  Future<PublishedCatalog?> loadLive({int known = 0}) async {
    _check();
    final live = versions.lastOrNull;
    return live?.version == known ? null : live;
  }

  @override
  Future<CatalogDraft?> loadDraft() async {
    _check();
    return draft;
  }

  @override
  Future<void> saveDraft(CatalogDraft next, {required String userId}) async {
    _check();
    if (next.revision != (draft?.revision ?? 0) + 1) {
      throw const CatalogConflict();
    }
    draft = next;
  }

  @override
  Future<void> publish(PublishedCatalog next, {required String userId}) async {
    _check();
    if (next.version != versions.length + 1) throw const CatalogConflict();
    versions.add(next);
  }

  @override
  Future<List<PublishedCatalog>> history() async {
    _check();
    return versions.reversed.toList();
  }
}

class _Service implements AccountService {
  @override
  Future<AccountUser?> start() async => null;
  @override
  Future<AccountUser> signIn(String email, String password) async =>
      AccountUser(id: 'user-1', email: email, usesPassword: true);
  @override
  Future<bool> isStillSignedIn() async => true;
  @override
  Future<void> signOut() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoCloud implements CloudStore {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('offline');
}

AdminController _controller(
  FakeCatalog service, {
  CatalogController? content,
}) => AdminController(
  service: service,
  userId: 'user-1',
  content: content ?? CatalogController(),
  saveDelay: Duration.zero,
);

Future<void> _open(
  WidgetTester tester,
  FakeCatalog service,
  PracticeStore store, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: studyTheme(),
      home: AdminPanel(store: store, service: service, userId: 'user-1'),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _publish(WidgetTester tester) async {
  await _tap(tester, find.byKey(const Key('admin-publish')));
  await _tap(tester, find.byKey(const Key('admin-publish-confirm')));
}

void main() {
  test(
    'edits save to the draft and reach learners only when published',
    () async {
      final service = FakeCatalog(), content = CatalogController();
      final admin = _controller(service, content: content);
      await admin.load();
      expect(admin.hasChanges, isFalse);
      admin.setShown([CatalogKey.courses], true);
      await admin.save();
      expect(service.draft!.revision, 1);
      expect(content.current.shows(CatalogKey.courses), isFalse);
      expect(admin.changes, ['Show: Courses']);
      expect(await admin.publish('Open courses'), isTrue);
      expect(content.current.shows(CatalogKey.courses), isTrue);
      expect(service.versions.single.note, 'Open courses');
      expect(admin.hasChanges, isFalse);

      final later = _controller(service);
      await later.load();
      expect(later.liveVersion, 1);
      expect(later.hasChanges, isFalse);
    },
  );

  test('two admins cannot overwrite each other', () async {
    final service = FakeCatalog();
    final one = _controller(service), two = _controller(service);
    await one.load();
    await two.load();
    one.setShown([CatalogKey.courses], true);
    await one.save();
    two.setShown([CatalogKey.check], false);
    await two.save();
    expect(two.conflict, isTrue);
    expect(await two.publish(''), isFalse);
    expect(service.versions, isEmpty);
    await two.load();
    expect(two.conflict, isFalse);
    expect(two.draft.shows(CatalogKey.courses), isTrue);
  });

  test('a failed save keeps the edit and can be repeated', () async {
    final service = FakeCatalog();
    final admin = _controller(service);
    await admin.load();
    service.offline = true;
    admin.setShown([CatalogKey.check], false);
    await admin.save();
    expect(admin.saveError, isNotNull);
    expect(await admin.publish(''), isFalse);
    service.offline = false;
    await admin.save();
    expect(admin.saveError, isNull);
    expect(service.draft!.data, contains('section:check'));
  });

  test(
    'unfinished work blocks publishing, and restore only fills the draft',
    () async {
      final service = FakeCatalog();
      final admin = _controller(service);
      await admin.load();
      admin.change(
        admin.draft.withProblem(const CatalogProblem(id: 'added-empty')),
      );
      expect(await admin.publish(''), isFalse);
      admin.change(
        admin.draft.withoutProblem('added-empty').withProblem(added),
      );
      expect(admin.changes, ['Add: Pair with a gap']);
      expect(await admin.publish('one'), isTrue);
      admin.change(admin.draft.copyWith(announcement: 'Two'));
      expect(await admin.publish('two'), isTrue);
      final old = (await admin.history()).last;
      admin.restore(old);
      expect(admin.draft.announcement, '');
      expect(admin.live.announcement, 'Two');
      expect(admin.changes, ['Remove the announcement']);
      admin.discard();
      expect(admin.hasChanges, isFalse);
    },
  );

  testWidgets('only an admin gets past the first page', (tester) async {
    final service = FakeCatalog()..admin = false;
    final store = PracticeStore();
    final account = AccountController(
      store: store,
      service: _Service(),
      cloud: _NoCloud.new,
      checkAdmin: service.isAdmin,
    );
    addTearDown(account.dispose);
    await account.signIn('admin@example.com', 'right-password');
    await tester.pumpWidget(
      MaterialApp(
        theme: studyTheme(),
        home: AccountScope(
          account: account,
          child: AdminScreen(store: store, service: service),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('user-1'), findsOneWidget);
    expect(find.byKey(const Key('admin-publish')), findsNothing);
    service.admin = true;
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('admin-publish')), findsOneWidget);
    await account.signOut(evenIfUnsaved: true);
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a section and hides one problem from a phone', (
    tester,
  ) async {
    final service = FakeCatalog(), store = PracticeStore();
    await _open(tester, service, store);
    expect(find.text('Nothing published yet'), findsOneWidget);
    await _tap(tester, find.text('Show & hide'));
    await _tap(tester, find.byKey(const Key('switch-section:courses')));
    expect(find.byKey(const Key('switch-course:sql')), findsOneWidget);
    await _tap(tester, find.text('Problems'));
    final first = blind75Entries.first.lesson;
    await tester.enterText(find.byKey(const Key('admin-search')), first.title);
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(Key('show-${first.id}')));
    await _publish(tester);
    expect(store.catalog.shows(CatalogKey.courses), isTrue);
    expect(store.catalog.showsProblem(first.id), isFalse);
    await _tap(tester, find.text('History'));
    expect(find.text('Version 1 · live'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('writes, previews and publishes a new problem', (tester) async {
    final service = FakeCatalog(), store = PracticeStore();
    await _open(tester, service, store, size: const Size(1200, 900));
    await _tap(tester, find.text('Problems'));
    await _tap(tester, find.byKey(const Key('admin-add')));
    expect(find.textContaining('things left'), findsOneWidget);
    Future<void> type(String id, String text) async {
      final field = find.byKey(Key('editor-$id'));
      await tester.ensureVisible(field);
      await tester.enterText(field, text);
      await tester.pumpAndSettle();
    }

    await type('title', 'Pair sum');
    await type('summary', 'Find two numbers that add to a target.');
    await type('statement', 'Return the places of two numbers that add up.');
    await type('example', 'nums = [2, 7], target = 9\nOutput: [0, 1]');
    await type('constraints', 'There is exactly one answer.');
    await type('hint-0', 'What have you already seen?');
    await type('explanation', 'Save each number in a map. O(n) time.');
    await _tap(tester, find.byKey(const Key('editor-trace-example')));
    expect(find.text('Ready to publish.'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('editor-starter'))).data,
      contains('def solve(nums: list[int]) -> int:'),
    );
    await _tap(tester, find.byKey(const Key('editor-preview')));
    expect(find.text('The problem'), findsWidgets);
    expect(find.text('Watch the dry run'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('watch-dry-run')));
    expect(find.text('Step 1 of 3'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await _tap(tester, find.byKey(const Key('editor-save')));
    expect(find.text('Pair sum'), findsOneWidget);
    await _publish(tester);
    expect(store.catalog.addedEntries.single.title, 'Pair sum');
    expect(store.sessions, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving the editor asks before losing edits', (tester) async {
    final service = FakeCatalog();
    await _open(tester, service, PracticeStore());
    await _tap(tester, find.text('Problems'));
    await _tap(tester, find.byKey(const Key('admin-add')));
    await tester.enterText(find.byKey(const Key('editor-title')), 'Half');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('editor-title')), findsNothing);
    expect(service.draft, isNull);
    expect(tester.takeException(), isNull);
  });
}
