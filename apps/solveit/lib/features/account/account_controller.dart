import 'dart:async';

import 'package:flutter/widgets.dart';

import '../coaching/session_controller.dart';
import 'account_service.dart';
import 'cloud_store.dart';
import 'cloud_sync.dart';

enum SyncStatus { idle, syncing, synced, failed, differentAccount }

enum AdminAccess { checking, denied, allowed, failed }

/// Optional account. Guests never connect to the account service.
class AccountController extends ChangeNotifier with WidgetsBindingObserver {
  AccountController({
    required this._store,
    AccountService? service,
    CloudStore Function()? cloud,
    this._checkAdmin,
  }) : _service = service ?? FirebaseAccountService(),
       _openCloud = cloud ?? FirestoreCloudStore.new {
    WidgetsBinding.instance.addObserver(this);
    _store.addListener(_scheduleSync);
    unawaited(_resume());
  }

  final PracticeStore _store;
  final AccountService _service;
  final CloudStore Function() _openCloud;
  final Future<bool> Function(String userId)? _checkAdmin;
  CloudStore? _cloud;
  Future<AccountUser?>? _starting;
  Future<bool>? _running;
  Timer? _timer;
  bool _disposed = false, _busy = false, _applying = false, _again = false;

  AccountUser? user;

  /// Shows the admin panel. The server checks again on every admin request.
  AdminAccess adminAccess = AdminAccess.checking;
  bool get isAdmin => adminAccess == AdminAccess.allowed;

  /// The account was deleted or its password changed on another device.
  bool endedElsewhere = false;
  SyncStatus status = SyncStatus.idle;
  DateTime? syncedAt;

  CloudSync get _sync =>
      CloudSync(_store, _cloud ??= _openCloud(), _store.lessons);

  Future<AccountUser?> _start() async {
    try {
      return await (_starting ??= _service.start().timeout(
        const Duration(seconds: 20),
      ));
    } catch (error) {
      _starting = null; // Offline or blocked. A later attempt starts again.
      debugPrint('Account service did not start: ${error.runtimeType}');
      throw const AccountException(
        'We can’t reach the sign-in service. Check your connection and try again.',
      );
    }
  }

  /// Reconnects only if this device was signed in before.
  Future<void> _resume() async {
    try {
      final state = await _store.repository.loadSyncState();
      if (state == null || _disposed) return;
      user = await _start();
      if (_disposed) return;
      notifyListeners();
      unawaited(refreshAdmin());
      if (user != null) await syncNow();
    } on AccountException {
      if (_disposed) return;
      status = SyncStatus.failed;
      notifyListeners();
    } catch (error) {
      debugPrint('Account could not resume: ${error.runtimeType}');
    }
  }

  /// Connects ahead of a sign-in tap and picks up a remembered user.
  Future<void> prepare() async {
    if (user != null) return;
    final remembered = await _start();
    if (_disposed || user != null || remembered == null) return;
    user = remembered;
    notifyListeners();
    unawaited(refreshAdmin());
    unawaited(syncNow());
  }

  Future<void> refreshAdmin() async {
    final current = user;
    if (current == null || _checkAdmin == null) return;
    try {
      final allowed = await _checkAdmin(current.id);
      if (_disposed || user?.id != current.id) return;
      adminAccess = allowed ? AdminAccess.allowed : AdminAccess.denied;
    } catch (error) {
      debugPrint('Admin check failed: ${error.runtimeType}');
      if (_disposed || user?.id != current.id) return;
      // A dropped connection does not end access that was already confirmed.
      if (!isAdmin) adminAccess = AdminAccess.failed;
    }
    notifyListeners();
  }

  Future<void> signInWithGoogle() => _signIn(_service.signInWithGoogle);
  Future<void> signIn(String email, String password) =>
      _signIn(() => _service.signIn(email, password));
  Future<void> createAccount(String email, String password) =>
      _signIn(() => _service.createAccount(email, password));

  Future<void> _signIn(Future<AccountUser> Function() action) async {
    await _start();
    user = await action();
    endedElsewhere = false;
    adminAccess = AdminAccess.checking;
    notifyListeners();
    unawaited(refreshAdmin());
    unawaited(syncNow());
  }

  Future<void> sendPasswordReset(String email) async {
    await _start();
    await _service.sendPasswordReset(email);
  }

  void _scheduleSync() {
    if (_applying) _again = true;
    if (user == null || _busy || _applying) return;
    if (status == SyncStatus.differentAccount) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 10), () => unawaited(syncNow()));
  }

  /// Returns whether everything on this device is now saved online.
  Future<bool> syncNow() =>
      _running ??= _syncOnce().whenComplete(() => _running = null);

  Future<bool> _syncOnce() async {
    _timer?.cancel();
    _again = false;
    final current = user;
    if (current == null || _disposed) return false;
    status = SyncStatus.syncing;
    notifyListeners();
    _applying = true;
    try {
      // Access can outlive a deleted account by up to an hour. Without this
      // check, another device could upload the deleted work again.
      if (!await _service.isStillSignedIn()) {
        await _service.signOut();
        _forget();
        endedElsewhere = true;
        return false;
      }
      await _sync.run(current.id);
      status = SyncStatus.synced;
      syncedAt = DateTime.now();
    } on DifferentAccount {
      status = SyncStatus.differentAccount;
    } catch (error) {
      debugPrint('Sync failed: ${error.runtimeType}');
      status = SyncStatus.failed;
    } finally {
      _applying = false;
      if (!_disposed) notifyListeners();
    }
    if (_again && status == SyncStatus.synced) {
      _again = false;
      _scheduleSync(); // Something changed while this was running.
    }
    return status == SyncStatus.synced;
  }

  /// Signs out and removes this account's work from the device. Returns false
  /// without changing anything if the latest work is not saved online yet.
  Future<bool> signOut({bool evenIfUnsaved = false}) async {
    if (status != SyncStatus.differentAccount) {
      await _running;
      final saved = await syncNow();
      if (user == null) return true; // Already ended. The work stays here.
      if (!saved && !evenIfUnsaved) return false;
    }
    _busy = true;
    try {
      final ownsDevice = await _sync.owner() == user?.id;
      await _service.signOut();
      _forget();
      if (ownsDevice || evenIfUnsaved) await _store.clearLocalWorkbook();
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
    return true;
  }

  /// Replaces work left here by another account with this account's work.
  Future<void> replaceDeviceWork() async {
    _busy = true;
    try {
      await _store.clearLocalWorkbook();
    } finally {
      _busy = false;
    }
    status = SyncStatus.idle;
    await syncNow();
  }

  /// Deletes the online copy and the account. Work on this device stays.
  Future<void> deleteAccount({String? password}) async {
    await _service.confirmIdentity(password: password);
    await _running;
    _busy = true;
    _timer?.cancel();
    try {
      final current = user!;
      await (_cloud ??= _openCloud()).deleteAll(current.id);
      await _service.deleteAccount();
      if (await _sync.owner() == current.id) {
        await _store.repository.saveSyncState(null);
      }
      _forget();
    } on AccountException {
      rethrow;
    } catch (_) {
      throw const AccountException(
        'We couldn’t finish deleting your account. Check your connection and try again.',
      );
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _forget() {
    _timer?.cancel();
    user = null;
    adminAccess = AdminAccess.checking;
    syncedAt = null;
    status = SyncStatus.idle;
    _starting = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (user == null || _busy || status == SyncStatus.differentAccount) return;
    if (state == AppLifecycleState.resumed ||
        (state == AppLifecycleState.paused && _timer?.isActive == true)) {
      unawaited(syncNow());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _store.removeListener(_scheduleSync);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// Makes the optional account available to screens below it.
class AccountScope extends InheritedNotifier<AccountController> {
  const AccountScope({
    super.key,
    required AccountController? account,
    required super.child,
  }) : super(notifier: account);

  static AccountController? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AccountScope>()?.notifier;
}
