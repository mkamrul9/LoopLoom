import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reasonmint/app.dart';
import 'package:reasonmint/data/lesson_catalog.dart';
import 'package:reasonmint/data/pilot_lessons.dart';
import 'package:reasonmint/data/session_repository.dart';
import 'package:reasonmint/domain/learner_preferences.dart';
import 'package:reasonmint/features/account/account_controller.dart';
import 'package:reasonmint/features/account/account_service.dart';
import 'package:reasonmint/features/account/cloud_store.dart';
import 'package:reasonmint/features/account/cloud_sync.dart';
import 'package:reasonmint/features/coaching/session_controller.dart';

class _Cloud implements CloudStore {
  final attempts = <String, Map<String, CloudAttempt>>{};
  final preferences = <String, String>{};
  bool offline = false;
  int writes = 0, _clock = 1000000;

  void _check() {
    if (offline) throw StateError('offline');
  }

  @override
  Future<List<CloudAttempt>> attemptsSince(String userId, int since) async {
    _check();
    return [
      ...?attempts[userId]?.values.where((item) => item.writtenAt > since),
    ]..sort((a, b) => a.writtenAt.compareTo(b.writtenAt));
  }

  @override
  Future<void> saveAttempts(String userId, List<CloudAttempt> items) async {
    _check();
    for (final item in items) {
      writes++;
      attempts.putIfAbsent(userId, () => {})[item.id] = CloudAttempt(
        id: item.id,
        updatedAt: item.updatedAt,
        data: item.data,
        writtenAt: _clock += 1000,
      );
    }
  }

  @override
  Future<String?> loadPreferences(String userId) async {
    _check();
    return preferences[userId];
  }

  @override
  Future<void> savePreferences(String userId, String data) async {
    _check();
    preferences[userId] = data;
  }

  @override
  Future<void> deleteAll(String userId) async {
    _check();
    attempts.remove(userId);
    preferences.remove(userId);
  }
}

class _Service implements AccountService {
  String id = 'ari';
  AccountUser? current;
  bool deleted = false, ended = false;
  int starts = 0;

  AccountUser _user() => current = AccountUser(
    id: id,
    email: '$id@example.com',
    usesPassword: true,
  );

  @override
  Future<AccountUser?> start() async {
    starts++;
    return current;
  }

  @override
  Future<bool> isStillSignedIn() async => !ended;

  @override
  Future<AccountUser> signInWithGoogle() async => _user();
  @override
  Future<AccountUser> signIn(String email, String password) async {
    if (password != 'right-password') {
      throw const AccountException('That email and password don’t match.');
    }
    return _user();
  }

  @override
  Future<AccountUser> createAccount(String email, String password) async =>
      _user();
  @override
  Future<void> sendPasswordReset(String email) async {}
  @override
  Future<void> confirmIdentity({String? password}) async {
    if (password != 'right-password') {
      throw const AccountException('That email and password don’t match.');
    }
  }

  @override
  Future<void> signOut() async => current = null;
  @override
  Future<void> deleteAccount() async {
    deleted = true;
    current = null;
  }
}

/// One device signed in to the shared cloud.
class _Device {
  _Device(this.cloud);
  final _Cloud cloud;
  final store = PracticeStore(repository: MemorySessionRepository());
  Future<void> sync([String user = 'ari']) =>
      CloudSync(store, cloud, allLessons).run(user);
}

Future<void> _tick() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('sync', () {
    late _Cloud cloud;
    late _Device phone, laptop;
    setUp(() {
      cloud = _Cloud();
      phone = _Device(cloud);
      laptop = _Device(cloud);
    });
    tearDown(() async {
      await phone.store.close();
      await laptop.store.close();
    });

    test('guest work uploads and appears on a second device', () async {
      phone.store
          .startOrResume(pilotLessons.first)
          .saveReasoningDraft('From the phone');
      laptop.store
          .startOrResume(pilotLessons[1])
          .saveReasoningDraft('From the laptop');
      await phone.sync();
      await laptop.sync();
      await phone.sync();
      for (final device in [phone, laptop]) {
        expect(
          device.store.sessions
              .map((session) => session.reasoningDraft)
              .toSet(),
          {'From the phone', 'From the laptop'},
        );
      }
      final writes = cloud.writes;
      await phone.sync();
      await laptop.sync();
      expect(cloud.writes, writes, reason: 'Nothing changed.');
    });

    test('the latest edit wins on both devices', () async {
      final mine = phone.store.startOrResume(pilotLessons.first)
        ..saveReasoningDraft('First');
      await phone.sync();
      await laptop.sync();
      mine.saveReasoningDraft('Older');
      await _tick();
      laptop.store.sessions.single.saveReasoningDraft('Newest');
      await laptop.sync();
      await phone.sync();
      await laptop.sync();
      expect(phone.store.sessions.single.reasoningDraft, 'Newest');
      expect(laptop.store.sessions.single.reasoningDraft, 'Newest');
    });

    test('a deletion reaches the other device and stays deleted', () async {
      final id = (phone.store.startOrResume(
        pilotLessons.first,
      )..saveReasoningDraft('Remove me')).id;
      await phone.sync();
      await laptop.sync();
      await _tick();
      await phone.store.deleteAttempt(id);
      await phone.sync();
      await laptop.sync();
      await phone.sync();
      expect(phone.store.sessions, isEmpty);
      expect(laptop.store.sessions, isEmpty);
      expect(cloud.attempts['ari']![id]!.deleted, isTrue);
      final writes = cloud.writes;
      await phone.sync();
      await laptop.sync();
      expect(cloud.writes, writes);
    });

    test('an attempt open on screen is not replaced until it closes', () async {
      phone.store.startOrResume(pilotLessons.first).saveReasoningDraft('First');
      await phone.sync();
      await laptop.sync();
      final open = phone.store.sessions.single..open = true;
      await _tick();
      laptop.store.sessions.single.saveReasoningDraft('From the laptop');
      await laptop.sync();
      await phone.sync();
      expect(phone.store.sessions.single, same(open));
      expect(open.reasoningDraft, 'First');
      expect(
        cloud.attempts['ari']!.values.single.data,
        contains('From the laptop'),
      );
      open.open = false;
      await phone.sync();
      expect(phone.store.sessions.single.reasoningDraft, 'From the laptop');
    });

    test('work from another account is never mixed in', () async {
      phone.store.startOrResume(pilotLessons.first).saveReasoningDraft('Mine');
      await phone.sync('ari');
      await expectLater(phone.sync('sam'), throwsA(isA<DifferentAccount>()));
      expect(cloud.attempts['sam'], isNull);
      expect(cloud.preferences['sam'], isNull);
    });

    test('private runner details and AI consent stay on the device', () async {
      await phone.store.updatePreferences(
        const LearnerPreferences(
          displayName: 'Ari',
          runnerAddress: 'http://127.0.0.1:8766',
          runnerToken: 'private-token',
          aiCoachConsent: true,
        ),
      );
      await phone.sync();
      final saved = cloud.preferences['ari']!;
      expect(saved, contains('Ari'));
      for (final private in ['private-token', '8766', 'aiCoachConsent']) {
        expect(saved, isNot(contains(private)));
      }
      await laptop.sync();
      expect(laptop.store.preferences.displayName, 'Ari');
      expect(laptop.store.preferences.runnerToken, isEmpty);
      await laptop.store.updatePreferences(
        laptop.store.preferences.copyWith(displayName: 'Ari B'),
      );
      await laptop.sync();
      await phone.sync();
      expect(phone.store.preferences.displayName, 'Ari B');
      expect(phone.store.preferences.runnerToken, 'private-token');
    });

    test('a broken cloud record does not stop the rest', () async {
      cloud.attempts['ari'] = {
        'bad': const CloudAttempt(
          id: 'bad',
          updatedAt: 5,
          data: '{oops',
          writtenAt: 5,
        ),
      };
      phone.store.startOrResume(pilotLessons.first).saveReasoningDraft('Good');
      await phone.sync();
      expect(phone.store.sessions, hasLength(1));
      expect(cloud.attempts['ari'], hasLength(2));
    });
  });

  group('account', () {
    late _Cloud cloud;
    late _Service service;
    late PracticeStore store;
    late AccountController account;
    setUp(() {
      cloud = _Cloud();
      service = _Service();
      store = PracticeStore(repository: MemorySessionRepository());
      account = AccountController(
        store: store,
        service: service,
        cloud: () => cloud,
      );
    });
    tearDown(() async {
      account.dispose();
      await store.close();
    });

    test('a guest never contacts the account service', () async {
      store.startOrResume(pilotLessons.first).saveReasoningDraft('Local');
      await _tick();
      expect(service.starts, 0);
    });

    test('sign out saves first, then clears the device', () async {
      store.startOrResume(pilotLessons.first).saveReasoningDraft('Keep me');
      await account.signIn('ari@example.com', 'right-password');
      cloud.offline = true;
      expect(await account.signOut(), isFalse);
      expect(account.user, isNotNull);
      expect(store.sessions, hasLength(1));
      cloud.offline = false;
      expect(await account.signOut(), isTrue);
      expect(account.user, isNull);
      expect(store.sessions, isEmpty);
      expect(cloud.attempts['ari']!.values.single.data, contains('Keep me'));
    });

    test('another account has to replace the work on purpose', () async {
      store.startOrResume(pilotLessons.first).saveReasoningDraft('Ari');
      await account.signIn('a@example.com', 'right-password');
      expect(await account.syncNow(), isTrue);
      service.id = 'sam';
      await account.signIn('s@example.com', 'right-password');
      await account.syncNow();
      expect(account.status, SyncStatus.differentAccount);
      expect(store.sessions, hasLength(1));
      await account.replaceDeviceWork();
      expect(account.status, SyncStatus.synced);
      expect(store.sessions, isEmpty);
      expect(cloud.attempts['sam'], isNull);
      expect(cloud.attempts['ari'], hasLength(1));
    });

    test('a deleted account gets nothing back from this device', () async {
      store.startOrResume(pilotLessons.first).saveReasoningDraft('Ari');
      await account.signIn('ari@example.com', 'right-password');
      await account.syncNow();
      cloud.attempts.clear(); // Deleted on another device.
      cloud.preferences.clear();
      service.ended = true;
      expect(await account.syncNow(), isFalse);
      expect(account.user, isNull);
      expect(account.endedElsewhere, isTrue);
      expect(cloud.attempts, isEmpty);
      expect(cloud.preferences, isEmpty);
      expect(store.sessions, hasLength(1));
      // After a password change the same account simply continues.
      service.ended = false;
      await account.signIn('ari@example.com', 'right-password');
      expect(account.endedElsewhere, isFalse);
      expect(await account.syncNow(), isTrue);
    });

    test(
      'deleting needs the password and removes only the cloud copy',
      () async {
        store.startOrResume(pilotLessons.first).saveReasoningDraft('Stay here');
        await account.signIn('ari@example.com', 'right-password');
        await account.syncNow();
        await expectLater(
          account.deleteAccount(password: 'wrong'),
          throwsA(isA<AccountException>()),
        );
        expect(cloud.attempts['ari'], isNotNull);
        await account.deleteAccount(password: 'right-password');
        expect(service.deleted, isTrue);
        expect(cloud.attempts['ari'], isNull);
        expect(cloud.preferences['ari'], isNull);
        expect(store.sessions, hasLength(1));
        expect(await store.repository.loadSyncState(), isNull);
      },
    );
  });

  testWidgets('phone learner signs in and out from settings', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cloud = _Cloud();
    final store = PracticeStore();
    await tester.pumpWidget(
      ReasonmintApp(
        store: store,
        createAccount: (store) => AccountController(
          store: store,
          service: _Service(),
          cloud: () => cloud,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Profile & settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-account')));
    await tester.pumpAndSettle();

    Future<void> submit(String password) async {
      await tester.enterText(
        find.byKey(const Key('account-email')),
        'ari@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('account-password')),
        password,
      );
      await tester.ensureVisible(find.byKey(const Key('account-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('account-submit')));
      await tester.pumpAndSettle();
    }

    await submit('wrong');
    expect(find.text('That email and password don’t match.'), findsOneWidget);
    await submit('right-password');
    expect(find.text('You’re signed in'), findsOneWidget);
    expect(find.textContaining('Backed up at'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account-submit')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await store.close();
  });
}
