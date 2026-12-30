import 'package:cloud_firestore/cloud_firestore.dart';

import '../coaching/firebase_runtime_config.dart';

class CloudAttempt {
  const CloudAttempt({
    required this.id,
    required this.updatedAt,
    this.data,
    this.writtenAt = 0,
  });
  final String id;

  /// When the learner last changed it, in milliseconds since the epoch.
  final int updatedAt;

  /// The attempt as JSON, or null once deleted.
  final String? data;

  /// Server time of the write; only used to ask for newer changes next time.
  final int writtenAt;
  bool get deleted => data == null;
}

/// One learner's saved work online. firestore.rules enforces the ownership.
abstract interface class CloudStore {
  Future<List<CloudAttempt>> attemptsSince(String userId, int writtenAt);
  Future<void> saveAttempts(String userId, List<CloudAttempt> attempts);
  Future<String?> loadPreferences(String userId);
  Future<void> savePreferences(String userId, String data);
  Future<void> deleteAll(String userId);
}

/// The one connection used for learners' work and the problem catalog. Its
/// settings can only be chosen before first use. Needs Firebase started.
final FirebaseFirestore sharedFirestore = () {
  final db = FirebaseFirestore.instance;
  // The local workbook is already the offline copy.
  db.settings = const Settings(persistenceEnabled: false);
  if (FirebaseRuntimeConfig.usesLocalFirebase) {
    db.useFirestoreEmulator('127.0.0.1', 8181);
  }
  return db;
}();

class FirestoreCloudStore implements CloudStore {
  final _db = sharedFirestore;
  static const _timeout = Duration(seconds: 20);

  CollectionReference<Map<String, dynamic>> _attempts(String userId) =>
      _db.collection('users').doc(userId).collection('attempts');
  DocumentReference<Map<String, dynamic>> _preferences(String userId) => _db
      .collection('users')
      .doc(userId)
      .collection('state')
      .doc('preferences');

  @override
  Future<List<CloudAttempt>> attemptsSince(String userId, int writtenAt) async {
    final found = await _attempts(userId)
        .where(
          'writtenAt',
          isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(writtenAt),
        )
        .orderBy('writtenAt')
        .get(const GetOptions(source: Source.server))
        .timeout(_timeout);
    return [
      for (final doc in found.docs)
        CloudAttempt(
          id: doc.id,
          updatedAt: doc['updatedAt'] as int,
          data: doc['deleted'] == true ? null : doc['data'] as String,
          writtenAt: (doc['writtenAt'] as Timestamp).millisecondsSinceEpoch,
        ),
    ];
  }

  @override
  Future<void> saveAttempts(String userId, List<CloudAttempt> attempts) async {
    // Small batches stay below Firestore's 10 MB request limit.
    for (var i = 0; i < attempts.length; i += 10) {
      final batch = _db.batch();
      for (final attempt in attempts.skip(i).take(10)) {
        batch.set(_attempts(userId).doc(attempt.id), {
          'data': attempt.data ?? '',
          'deleted': attempt.deleted,
          'updatedAt': attempt.updatedAt,
          'writtenAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit().timeout(_timeout);
    }
  }

  @override
  Future<String?> loadPreferences(String userId) async {
    final doc = await _preferences(
      userId,
    ).get(const GetOptions(source: Source.server)).timeout(_timeout);
    return doc.data()?['data'] as String?;
  }

  @override
  Future<void> savePreferences(String userId, String data) =>
      _preferences(userId)
          .set({'data': data, 'writtenAt': FieldValue.serverTimestamp()})
          .timeout(_timeout);

  @override
  Future<void> deleteAll(String userId) async {
    while (true) {
      final page = await _attempts(userId)
          .limit(100)
          .get(const GetOptions(source: Source.server))
          .timeout(_timeout);
      if (page.docs.isEmpty) break;
      final batch = _db.batch();
      for (final doc in page.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit().timeout(_timeout);
    }
    await _preferences(userId).delete().timeout(_timeout);
  }
}
