import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reasonmint/app.dart';
import 'package:reasonmint/data/blind75_curriculum.dart';
import 'package:reasonmint/data/catalog.dart';
import 'package:reasonmint/data/lesson_catalog.dart';
import 'package:reasonmint/data/mastery300_curriculum.dart';
import 'package:reasonmint/data/practice_paths.dart';
import 'package:reasonmint/data/session_repository.dart';
import 'package:reasonmint/domain/lesson.dart';
import 'package:reasonmint/features/catalog/catalog_controller.dart';
import 'package:reasonmint/features/coaching/session_controller.dart';
import 'package:sembast/sembast_memory.dart';

const added = CatalogProblem(
  id: 'added-test1',
  title: 'Pair with a gap',
  pattern: 'Two pointers',
  summary: 'Find two numbers a fixed distance apart.',
  statement: 'Given a sorted list, find two numbers that differ by the gap.',
  example: 'nums = [1, 4, 6], gap = 2\nOutput: true',
  constraints: 'The list has 1 to 1000 numbers.',
  edgeCases: ['A list with one number'],
  hints: ['Look at two places at once.'],
  explanation: 'Move the pointer that fixes the difference. O(n) time.',
  arguments: [
    BlindArgument('nums', BlindValueKind.integerList),
    BlindArgument('gap', BlindValueKind.integer),
  ],
  result: BlindValueKind.boolean,
  trace: '''goal: Find a gap of 2
row: 1, 4, 6
Start | Compare the first two. | l=0 r=1
Too big | Move the left one. | l=1 r=2 | 6 - 4 = 2
Found | The gap matches. | done=1,2''',
);

class _Source implements CatalogSource {
  PublishedCatalog? live;
  bool fails = false;
  int asked = 0;

  @override
  Future<PublishedCatalog?> loadLive({int known = 0}) async {
    asked++;
    if (fails) throw StateError('offline');
    return live?.version == known ? null : live;
  }
}

class _Cache implements CatalogCache {
  PublishedCatalog? value;
  DateTime? checked;
  @override
  Future<PublishedCatalog?> load() async => value;
  @override
  Future<void> save(PublishedCatalog next) async => value = next;
  @override
  Future<DateTime?> lastChecked() async => checked;
  @override
  Future<void> setLastChecked(DateTime time) async => checked = time;
}

PublishedCatalog _published(int version, Catalog catalog) =>
    PublishedCatalog(version: version, data: catalog.encode());

void main() {
  test('the shipped catalog hides the courses and shows every problem', () {
    final catalog = Catalog();
    expect(catalog.shows(CatalogKey.courses), isFalse);
    expect(catalog.shows(CatalogKey.patterns), isTrue);
    expect(catalog.visibleLessons.length, allLessons.length);
    expect(catalog.issues, isEmpty);
    // “New problems” only appears once there is one.
    expect(catalog.paths.map((path) => path.index), [0, 2, 3, 5, 6, 7, 1, 4]);
    for (final path in catalog.paths) {
      expect(
        catalog.pathLessons(path.index),
        PracticePath.builtIn(path.index),
        reason: path.name,
      );
    }
    expect(generalGuidanceIds.length, 135);
  });

  test('a new problem gets starters, a dry run and its own path', () {
    expect(added.issues, isEmpty);
    final catalog = Catalog().withProblem(added);
    final lesson = catalog.lesson(added.id)!;
    expect(catalog.pathLessons(PracticePath.added), [lesson]);
    expect(catalog.path(PracticePath.added).name, 'New problems');
    expect(lesson.questions.length, 5);
    expect(lesson.checks.length, 5);
    expect(lesson.trace!.steps.length, 3);
    expect(
      lesson.starters[CodeLanguage.python],
      contains('def solve(nums: list[int], gap: int) -> bool:'),
    );
    expect(lesson.starters.keys, unorderedEquals(CodeLanguage.values));
    expect(catalog.issues, isEmpty);
  });

  test('every built-in problem can be opened in the editor and kept', () {
    for (final lesson in allLessons) {
      final edit = CatalogProblem.from(lesson);
      expect(edit.issues, isEmpty, reason: lesson.id);
      final edited = Catalog().withProblem(edit).lesson(lesson.id)!;
      expect(edited.statement, lesson.statement.trim());
      expect(edited.hints, [for (final hint in lesson.hints) hint.trim()]);
      expect(edited.questions, lesson.questions);
      expect(edited.checks, lesson.checks);
    }
  });

  test('editing and undoing a built-in problem', () {
    final original = blind75Entries.first;
    final id = original.lesson.id;
    final json = CatalogProblem.from(original.lesson).toJson()
      ..['title'] = 'New name';
    var catalog = Catalog().withProblem(CatalogProblem.fromJson(json));
    expect(catalog.lesson(id)!.title, 'New name');
    expect(catalog.pathLessons(3).first.title, 'New name');
    final entry = catalog.entries(blind75Entries).first;
    expect(entry.number, original.number);
    expect(entry.slug, original.slug);
    expect(catalog.addedEntries, isEmpty);
    catalog = catalog.withoutProblem(id);
    expect(catalog.lesson(id), same(original.lesson));
  });

  test('hidden problems leave the lists but can still be opened', () {
    final id = blind75Entries.first.lesson.id;
    final catalog = Catalog().setShown([CatalogKey.problem(id)], false);
    expect(catalog.pathLessons(3).length, 74);
    expect(catalog.entries(blind75Entries).length, 74);
    expect(catalog.visibleLessons.any((lesson) => lesson.id == id), isFalse);
    expect(catalog.lesson(id), isNotNull);
  });

  test('a hidden path falls back to a visible one, and one must remain', () {
    final catalog = Catalog().setShown([CatalogKey.path(3)], false);
    expect(catalog.path(3).index, 0);
    expect(catalog.path(4).index, 4);
    final none = catalog.setShown([
      for (final path in PracticePath.all) CatalogKey.path(path.index),
    ], false);
    expect(none.paths, isEmpty);
    expect(none.issues, isNotEmpty);
  });

  test('saves, reads back and refuses damaged data', () {
    final catalog = Catalog(
      defaultSteps: 5,
      announcement: 'Hello',
    ).withProblem(added).setShown([CatalogKey.check], false);
    expect(Catalog.parse(catalog.encode()).encode(), catalog.encode());
    for (final bad in [
      '',
      '[]',
      '{}',
      '{"schema":2}',
      catalog.encode().replaceFirst('"defaultSteps":5', '"defaultSteps":4'),
      'x' * (Catalog.maxLength + 1),
    ]) {
      expect(() => Catalog.parse(bad), throwsFormatException);
    }
  });

  test('an unreadable problem is skipped for learners, not for admins', () {
    final json =
        jsonDecode(Catalog().withProblem(added).encode())
            as Map<String, Object?>;
    ((json['problems']! as List).first as Map)['result'] = 'from the future';
    final data = jsonEncode(json);
    expect(Catalog.parse(data).problems, isEmpty);
    expect(() => Catalog.parse(data, strict: true), throwsFormatException);
  });

  test('unfinished problems are explained and never reach learners', () {
    const empty = CatalogProblem(id: 'added-empty');
    expect(empty.issues.length, greaterThan(5));
    final catalog = Catalog().withProblem(empty);
    expect(catalog.lesson(empty.id), isNull);
    expect(catalog.paths.any((path) => path.index == 8), isFalse);
    expect(catalog.issues.single, startsWith('Untitled problem:'));
    CatalogProblem changed(Map<String, Object?> changes) =>
        CatalogProblem.fromJson({...added.toJson(), ...changes});
    for (final name in ['class', '1st', 'a b', 'Nums', '']) {
      expect(
        changed({
          'arguments': [
            {'name': name, 'kind': 'integer'},
          ],
        }).issues,
        isNotEmpty,
        reason: name,
      );
    }
    for (final url in ['http://a.com', 'javascript:alert(1)', 'https://x']) {
      expect(changed({'sourceUrl': url}).issues, isNotEmpty, reason: url);
    }
    expect(changed({'sourceUrl': 'https://a.com/b'}).issues, isEmpty);
    expect(changed({'trace': 'Start | no row'}).issues, isNotEmpty);
  });

  test('publishing keeps private work private', () {
    final hidden = Catalog().withProblem(added).setShown([
      CatalogKey.problem(added.id),
    ], false);
    final first = hidden.forPublishing(null);
    expect(first.problems, isEmpty);
    expect(first.encode(), isNot(contains(added.id)));
    // Once learners have seen it, hiding keeps their saved work openable.
    final live = Catalog().withProblem(added);
    expect(hidden.forPublishing(live).problems.single.id, added.id);
    // A half-finished hidden edit does not replace the working one.
    final broken = hidden.withProblem(
      CatalogProblem.fromJson({...added.toJson(), 'statement': ''}),
    );
    expect(
      broken.forPublishing(live).problems.single.statement,
      added.statement,
    );
  });

  test('the controller keeps working offline and with bad data', () async {
    final source = _Source(), cache = _Cache();
    final controller = CatalogController(source: source, cache: cache);
    source.fails = true;
    await controller.refresh();
    expect(controller.version, 0);
    source
      ..fails = false
      ..live = const PublishedCatalog(version: 1, data: 'broken');
    await controller.refresh();
    expect(controller.version, 0);
    expect(cache.value, isNull);
    source.live = _published(2, Catalog(announcement: 'Hi'));
    await controller.refresh();
    expect(controller.current.announcement, 'Hi');
    // Once the server has answered, it is left alone for a while, even after
    // a restart. A failed check does not count.
    final asked = source.asked;
    expect(asked, 3);
    await CatalogController(source: source, cache: cache).refresh();
    expect(source.asked, asked);
    cache.checked = DateTime.now().subtract(const Duration(hours: 7));
    await controller.refresh();
    expect(source.asked, asked + 1);
    cache.checked = DateTime.now().add(const Duration(days: 2));
    await controller.refresh();
    expect(source.asked, asked + 2);

    final offline = CatalogController(cache: cache);
    await offline.loadCached();
    expect(offline.current.announcement, 'Hi');
    expect(offline.version, 2);
    cache.value = const PublishedCatalog(version: 3, data: '{');
    final damaged = CatalogController(cache: cache);
    await damaged.loadCached();
    expect(damaged.version, 0);
  });

  test(
    'the device copy survives a restart and clearing the workbook',
    () async {
      final database = await databaseFactoryMemory.openDatabase('catalog.db');
      final cache = SembastCatalogCache(database);
      expect(await cache.load(), isNull);
      expect(await cache.lastChecked(), isNull);
      final time = DateTime(2026, 12, 30, 9);
      await cache.save(_published(4, Catalog(announcement: 'Kept')));
      await cache.setLastChecked(time);
      final store = PracticeStore(
        repository: SembastSessionRepository(database),
      );
      await store.clearLocalWorkbook();
      final restarted = CatalogController(cache: SembastCatalogCache(database));
      await restarted.loadCached();
      expect(restarted.version, 4);
      expect(restarted.current.announcement, 'Kept');
      expect(await cache.lastChecked(), time);
    },
  );

  test('saved work on a new problem opens when the problem arrives', () async {
    final full = CatalogController(initial: Catalog().withProblem(added));
    final repository = MemorySessionRepository();
    final first = PracticeStore(repository: repository, catalog: full);
    final session = first.startOrResume(full.current.lesson(added.id)!)
      ..chooseStepCount(3);
    session.submit('Input is a sorted list and a gap, output is true or false');
    await first.flush();

    final late = CatalogController();
    final second = await PracticeStore.load(
      repository,
      late.current.lessons,
      catalog: late,
    );
    expect(second.sessions, isEmpty);
    expect(second.unavailableAttempts, 1);
    await late.adopt(_published(1, full.current));
    expect(second.unavailableAttempts, 0);
    expect(second.sessions.single.lesson.id, added.id);
  });

  testWidgets('learners only see what is published', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = CatalogController();
    final store = PracticeStore(catalog: controller);
    await tester.pumpWidget(ReasonmintApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    expect(find.text('Courses'), findsNothing);
    expect(tester.takeException(), isNull);

    await controller.adopt(
      _published(
        1,
        Catalog(hidden: const {}, announcement: 'New today').withProblem(added),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Courses'), findsOneWidget);
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('New today'), findsOneWidget);
    await tester.tap(find.text('Practice'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('see-added')));
    await tester.pumpAndSettle();
    expect(find.text('Pair with a gap'), findsOneWidget);
    expect(store.preferences.selectedTrack, PracticePath.added);

    await controller.adopt(
      _published(
        2,
        Catalog(
          hidden: {
            CatalogKey.courses,
            CatalogKey.patterns,
            CatalogKey.check,
            for (final path in PracticePath.all)
              if (path.index != PracticePath.added) CatalogKey.path(path.index),
          },
        ).withProblem(added),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Learn'), findsNothing);
    expect(find.text('New today'), findsNothing);
    await tester.tap(find.text('Practice').last);
    await tester.pumpAndSettle();
    expect(find.text('Pair with a gap'), findsOneWidget);
    expect(find.textContaining('LeetCode'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final link in [
    '/essentials',
    '/essentials/sql/joins',
    '/essentials/lab',
  ]) {
    testWidgets('a link to hidden courses goes to patterns: $link', (
      tester,
    ) async {
      await tester.pumpWidget(
        ReasonmintApp(store: PracticeStore(), initialLocation: link),
      );
      await tester.pumpAndSettle();
      expect(find.text('Learn'), findsWidgets);
      expect(find.text('Courses'), findsNothing);
      expect(find.byKey(const Key('open-shop-lab')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a hidden problem opens only for someone with work on it', (
    tester,
  ) async {
    final lesson = blind75Entries.first.lesson;
    final catalog = Catalog().setShown([CatalogKey.problem(lesson.id)], false);
    final store = PracticeStore(catalog: CatalogController(initial: catalog));
    await tester.pumpWidget(
      ReasonmintApp(
        store: store,
        initialLocation: '/learn/problem/${lesson.id}',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('The problem'), findsNothing);
    expect(store.sessions, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    final mine = PracticeStore(catalog: CatalogController(initial: catalog))
      ..startOrResume(lesson);
    await tester.pumpWidget(
      ReasonmintApp(
        key: UniqueKey(),
        store: mine,
        initialLocation: '/learn/problem/${lesson.id}',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('The problem'), findsOneWidget);
  });
}
