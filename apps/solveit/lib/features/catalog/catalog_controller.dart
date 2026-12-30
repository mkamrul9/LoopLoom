import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import '../../data/catalog.dart';

/// A published catalog as the server holds it.
class PublishedCatalog {
  const PublishedCatalog({
    required this.version,
    required this.data,
    this.publishedAt,
    this.note = '',
  });
  final int version;
  final String data, note;
  final DateTime? publishedAt;
}

/// Where the live catalog comes from. Everyone may read it.
abstract interface class CatalogSource {
  /// The published catalog, or null when there is none or it is still [known].
  Future<PublishedCatalog?> loadLive({int known = 0});
}

/// Keeps the last catalog on the device, so it works offline.
abstract interface class CatalogCache {
  Future<PublishedCatalog?> load();
  Future<void> save(PublishedCatalog value);

  /// When the server last answered.
  Future<DateTime?> lastChecked();
  Future<void> setLastChecked(DateTime time);
}

class SembastCatalogCache implements CatalogCache {
  SembastCatalogCache(this.database);
  final Database database;
  // Separate from the workbook: clearing your work keeps the problem list.
  static final _store = stringMapStoreFactory.store('catalog');
  final _record = _store.record('live'), _checked = _store.record('checked');

  @override
  Future<PublishedCatalog?> load() async {
    final value = await _record.get(database);
    if (value case {'version': final int version, 'data': final String data}) {
      return PublishedCatalog(version: version, data: data);
    }
    return null;
  }

  @override
  Future<void> save(PublishedCatalog value) =>
      _record.put(database, {'version': value.version, 'data': value.data});

  @override
  Future<DateTime?> lastChecked() async {
    final at = (await _checked.get(database))?['at'];
    return at is int ? DateTime.fromMillisecondsSinceEpoch(at) : null;
  }

  @override
  Future<void> setLastChecked(DateTime time) =>
      _checked.put(database, {'at': time.millisecondsSinceEpoch});
}

/// The catalog in use. A missing, broken or unreachable one never stops the
/// app: it keeps the last good copy, or the one it shipped with.
class CatalogController extends ChangeNotifier {
  CatalogController({
    Catalog? initial,
    this.cache,
    this.source,
    this.checkEvery = const Duration(hours: 6),
  }) : _current = initial ?? Catalog();

  final CatalogCache? cache;
  final CatalogSource? source;

  /// Checking starts Firebase and its abuse protection, which have daily and
  /// monthly free limits that sign-in also needs.
  final Duration checkEvery;
  Catalog _current;
  int _version = 0;
  Future<void>? _refreshing;
  bool _disposed = false;

  Catalog get current => _current;

  /// 0 until something has been published.
  int get version => _version;

  /// Applies the copy saved on this device. Call before opening the workbook.
  Future<void> loadCached() async {
    try {
      final saved = await cache?.load();
      if (saved != null) _apply(saved);
    } catch (error) {
      debugPrint('Saved catalog ignored: ${error.runtimeType}');
    }
  }

  /// Looks for a newer version, unless this device did so recently.
  Future<void> refresh() => source == null
      ? Future.value()
      : _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> _refresh() async {
    try {
      final now = DateTime.now(), last = await cache?.lastChecked();
      // A time in the future means the clock changed.
      if (last != null &&
          !last.isAfter(now) &&
          now.difference(last) < checkEvery) {
        return;
      }
      final live = await source!.loadLive(known: _version);
      if (live != null) await adopt(live);
      await cache?.setLastChecked(now);
    } catch (error) {
      debugPrint('Catalog not refreshed: ${error.runtimeType}');
    }
  }

  /// Uses [live] from now on and keeps a copy for offline use.
  Future<void> adopt(PublishedCatalog live) async {
    if (_disposed || live.version == _version) return;
    _apply(live);
    notifyListeners();
    try {
      await cache?.save(live);
    } catch (error) {
      debugPrint('Catalog not saved: ${error.runtimeType}');
    }
  }

  void _apply(PublishedCatalog value) {
    final next = Catalog.parse(value.data);
    if (next.paths.isEmpty) throw const FormatException('Nothing to practice');
    _current = next;
    _version = value.version;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
