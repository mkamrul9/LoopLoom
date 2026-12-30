import 'package:cloud_firestore/cloud_firestore.dart';

import '../account/cloud_store.dart';
import '../coaching/firebase_runtime_config.dart';
import 'catalog_controller.dart';

/// The admin's unpublished work.
class CatalogDraft {
  const CatalogDraft({required this.revision, required this.data});
  final int revision;
  final String data;
}

/// Someone else saved or published first.
class CatalogConflict implements Exception {
  const CatalogConflict();
}

/// What the admin panel needs. firestore.rules decides who may use it; the
/// app only hides the button.
abstract interface class CatalogAdmin implements CatalogSource {
  Future<bool> isAdmin(String userId);
  Future<CatalogDraft?> loadDraft();
  Future<void> saveDraft(CatalogDraft draft, {required String userId});
  Future<void> publish(PublishedCatalog next, {required String userId});
  Future<List<PublishedCatalog>> history();
}

class FirestoreCatalog implements CatalogAdmin {
  const FirestoreCatalog();

  static const _timeout = Duration(seconds: 20);
  static const _server = GetOptions(source: Source.server);

  Future<FirebaseFirestore> _open() async {
    await FirebaseRuntimeConfig.initialize();
    return sharedFirestore;
  }

  DocumentReference<Map<String, dynamic>> _live(FirebaseFirestore db) =>
      db.collection('catalog').doc('live');
  CollectionReference<Map<String, dynamic>> _versions(FirebaseFirestore db) =>
      _live(db).collection('versions');
  DocumentReference<Map<String, dynamic>> _draft(FirebaseFirestore db) =>
      db.collection('catalog').doc('draft');

  static PublishedCatalog? _read(Map<String, dynamic>? data) => data == null
      ? null
      : PublishedCatalog(
          version: data['version'] as int,
          data: data['data'] as String,
          note: data['note'] as String? ?? '',
          publishedAt: (data['writtenAt'] as Timestamp?)?.toDate(),
        );

  /// Reads the small pointer first, so an unchanged catalog costs almost no
  /// download.
  @override
  Future<PublishedCatalog?> loadLive({int known = 0}) async {
    final db = await _open();
    final pointer = (await _live(db).get(_server).timeout(_timeout)).data();
    final version = pointer?['version'] as int?;
    if (version == null || version == known) return null;
    return _read(
      (await _versions(
        db,
      ).doc('$version').get(_server).timeout(_timeout)).data(),
    );
  }

  @override
  Future<bool> isAdmin(String userId) async {
    final db = await _open();
    final doc = await db
        .collection('admins')
        .doc(userId)
        .get(_server)
        .timeout(_timeout);
    return doc.exists;
  }

  @override
  Future<CatalogDraft?> loadDraft() async {
    final db = await _open();
    final data = (await _draft(db).get(_server).timeout(_timeout)).data();
    return data == null
        ? null
        : CatalogDraft(
            revision: data['revision'] as int,
            data: data['data'] as String,
          );
  }

  Future<T> _guard<T>(Future<T> action) async {
    try {
      return await action.timeout(_timeout);
    } on FirebaseException catch (error) {
      // The rules refuse a number that is not the next one.
      if (error.code == 'permission-denied') throw const CatalogConflict();
      rethrow;
    }
  }

  @override
  Future<void> saveDraft(CatalogDraft draft, {required String userId}) async {
    final db = await _open();
    await _guard(
      _draft(db).set({
        'data': draft.data,
        'revision': draft.revision,
        'by': userId,
        'writtenAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  @override
  Future<void> publish(PublishedCatalog next, {required String userId}) async {
    final db = await _open();
    final batch = db.batch()
      ..set(_live(db), {
        'version': next.version,
        'writtenAt': FieldValue.serverTimestamp(),
      })
      ..set(_versions(db).doc('${next.version}'), {
        'data': next.data,
        'version': next.version,
        'note': next.note,
        'by': userId,
        'writtenAt': FieldValue.serverTimestamp(),
      });
    await _guard(batch.commit());
  }

  @override
  Future<List<PublishedCatalog>> history() async {
    final db = await _open();
    final found = await _versions(db)
        .orderBy('version', descending: true)
        .limit(15)
        .get(_server)
        .timeout(_timeout);
    return [for (final doc in found.docs) ?_read(doc.data())];
  }
}
