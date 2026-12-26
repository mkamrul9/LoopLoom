import 'dart:convert';
import 'dart:math';

import '../../domain/learner_preferences.dart';
import '../../domain/lesson.dart';
import '../coaching/session_controller.dart';
import 'cloud_store.dart';

/// This device holds work that belongs to a different account.
class DifferentAccount implements Exception {
  const DifferentAccount();
}

/// Two-way sync between the local workbook and one learner's cloud copy.
/// For each attempt the most recent change wins. Private runner details and
/// AI consent never leave the device.
class CloudSync {
  CloudSync(this.store, this.cloud, this.lessons);
  final PracticeStore store;
  final CloudStore cloud;
  final List<Lesson> lessons;

  static const _localOnly = ['aiCoachConsent', 'runnerAddress', 'runnerToken'];
  static const maxAttemptLength = 900000;
  // Re-reads a little so a write that was in flight last time is not missed.
  static const _overlap = Duration(minutes: 2);

  /// The account this device's work belongs to, or null for a guest workbook.
  Future<String?> owner() async =>
      (await store.repository.loadSyncState())?['userId'] as String?;

  Future<void> run(String userId) async {
    final state = await store.repository.loadSyncState();
    if (state != null && state['userId'] != userId) {
      throw const DifferentAccount();
    }
    await store.flush();
    var cursor = state?['cursor'] as int? ?? 0;
    final pushed = <String, int>{
      ...?(state?['pushed'] as Map?)?.cast<String, int>(),
    };

    final remote = await cloud.attemptsSince(
      userId,
      max(0, cursor - _overlap.inMilliseconds),
    );
    final local = store.syncRecords;
    final deletedHere = await store.repository.loadDeletedIds();
    final incoming = <String, Map<String, Object?>>{};
    final removed = <String>{};
    final openElsewhereChanged = <String>{};
    for (final attempt in remote) {
      final mine = local[attempt.id];
      if (store.isOpen(attempt.id)) {
        if (mine == null || attempt.updatedAt > _millis(mine)) {
          openElsewhereChanged.add(attempt.id);
        }
        continue;
      }
      final newer = mine == null
          ? !deletedHere.contains(attempt.id) ||
                attempt.updatedAt > (pushed[attempt.id] ?? 0)
          : attempt.updatedAt > _millis(mine);
      if (attempt.deleted) {
        // -1 marks a deletion the cloud already knows about.
        if (mine == null || newer) pushed[attempt.id] = -1;
        if (mine != null && newer) removed.add(attempt.id);
      } else if (newer) {
        final record = _decode(attempt.data!);
        if (record == null || record['id'] != attempt.id) continue;
        incoming[attempt.id] = record;
        pushed[attempt.id] = attempt.updatedAt;
      }
    }
    if (incoming.isNotEmpty || removed.isNotEmpty) {
      await store.applyRemote(
        records: incoming,
        deletedIds: removed,
        lessons: lessons,
      );
    }
    // An open attempt was skipped above, so ask for it again next time.
    if (openElsewhereChanged.isEmpty) {
      cursor = remote.fold(cursor, (at, item) => max(at, item.writtenAt));
    }

    final outgoing = <CloudAttempt>[];
    for (final MapEntry(key: id, value: record) in store.syncRecords.entries) {
      final at = _millis(record);
      if (openElsewhereChanged.contains(id)) continue;
      if ((pushed[id] ?? -1) >= at) continue;
      final data = jsonEncode(record);
      if (utf8.encode(data).length > maxAttemptLength) continue;
      outgoing.add(CloudAttempt(id: id, updatedAt: at, data: data));
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final id in await store.repository.loadDeletedIds()) {
      // Only attempts the cloud has seen need a deletion marker.
      if (!pushed.containsKey(id) || pushed[id]! < 0) continue;
      outgoing.add(CloudAttempt(id: id, updatedAt: max(now, pushed[id]! + 1)));
    }
    if (outgoing.isNotEmpty) await cloud.saveAttempts(userId, outgoing);
    for (final attempt in outgoing) {
      pushed[attempt.id] = attempt.deleted ? -1 : attempt.updatedAt;
    }

    final preferences = await _syncPreferences(
      userId,
      state?['preferences'] as String?,
    );
    await store.repository.saveSyncState({
      'userId': userId,
      'cursor': cursor,
      'pushed': pushed,
      'preferences': preferences,
    });
  }

  Future<String> _syncPreferences(String userId, String? base) async {
    final remote = await cloud.loadPreferences(userId);
    final mine = _encode(store.preferences);
    if (remote == mine) return mine;
    final theirs = remote == null ? null : _decode(remote);
    if (theirs == null || (base != null && remote == base)) {
      await cloud.savePreferences(userId, mine);
      return mine;
    }
    final merged = _merge(
      LearnerPreferences.fromJson(theirs),
      takeTheirs: mine == base,
      preferTheirs: base == null && !store.preferences.onboardingSeen,
    );
    await store.updatePreferences(merged);
    final result = _encode(merged);
    if (result != remote) await cloud.savePreferences(userId, result);
    return result;
  }

  LearnerPreferences _merge(
    LearnerPreferences theirs, {
    required bool takeTheirs,
    required bool preferTheirs,
  }) {
    final mine = store.preferences;
    final base = takeTheirs || preferTheirs ? theirs : mine;
    final local = base.copyWith(
      aiCoachConsent: mine.aiCoachConsent,
      runnerAddress: mine.runnerAddress,
      runnerToken: mine.runnerToken,
    );
    if (takeTheirs) return local;
    return local.copyWith(
      savedLessonIds: {...theirs.savedLessonIds, ...mine.savedLessonIds},
      completedEssentialsLessonIds: {
        ...theirs.completedEssentialsLessonIds,
        ...mine.completedEssentialsLessonIds,
      },
      essentialsResponses: {
        ...theirs.essentialsResponses,
        ...mine.essentialsResponses,
      },
      unlockedReferenceIds: {
        ...theirs.unlockedReferenceIds,
        ...mine.unlockedReferenceIds,
      },
      pointsBalance: min(theirs.pointsBalance, mine.pointsBalance),
    );
  }

  static int _millis(Map<String, Object?> record) =>
      recordUpdatedAt(record).millisecondsSinceEpoch;

  static String _encode(LearnerPreferences preferences) {
    final json = preferences.toJson();
    _localOnly.forEach(json.remove);
    return jsonEncode(json);
  }

  static Map<String, Object?>? _decode(String data) {
    try {
      return Map<String, Object?>.from(jsonDecode(data) as Map);
    } catch (_) {
      return null; // Written by a newer or broken version; leave it alone.
    }
  }
}
