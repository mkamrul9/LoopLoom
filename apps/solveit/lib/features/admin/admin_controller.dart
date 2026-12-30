import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/catalog.dart';
import '../../data/lesson_catalog.dart';
import '../../data/mastery300_curriculum.dart';
import '../../data/practice_paths.dart';
import '../catalog/catalog_controller.dart';
import '../catalog/catalog_service.dart';

/// Holds the admin's draft. Every edit saves itself to the draft; learners see
/// nothing until [publish].
class AdminController extends ChangeNotifier {
  AdminController({
    required this.service,
    required this.userId,
    required this.content,
    this.saveDelay = const Duration(milliseconds: 800),
  });

  final CatalogAdmin service;
  final String userId;

  /// This device's own catalog, updated right after publishing.
  final CatalogController content;
  final Duration saveDelay;

  Catalog _draft = Catalog();
  Catalog _live = Catalog();
  PublishedCatalog? _published;
  int _revision = 0;
  String _savedDraft = '';
  Timer? _timer;
  Future<void>? _saving;
  bool _disposed = false;

  bool loading = true, publishing = false;

  /// The page cannot be used until this is solved by loading again.
  String? loadError;

  /// The last save failed. The edit is still here.
  String? saveError;

  /// Another admin, or another tab, changed the draft or published first.
  bool conflict = false;

  Catalog get draft => _draft;
  Catalog get live => _live;
  int get liveVersion => _published?.version ?? 0;
  DateTime? get publishedAt => _published?.publishedAt;
  bool get saving => _saving != null || _timer != null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    _timer?.cancel();
    _timer = null;
    loading = true;
    loadError = saveError = null;
    conflict = false;
    _notify();
    try {
      final (published, saved) = await (
        service.loadLive(),
        service.loadDraft(),
      ).wait;
      _published = published;
      _live = published == null
          ? Catalog()
          : Catalog.parse(published.data, strict: true);
      _draft = saved == null ? _live : Catalog.parse(saved.data, strict: true);
      _revision = saved?.revision ?? 0;
      _savedDraft = _draft.encode();
    } catch (error) {
      debugPrint('Admin data not loaded: $error');
      loadError = switch (error) {
        FormatException() =>
          'This was saved by a newer version of the app. Update the app.',
        _ =>
          'Could not load the admin data. Check your connection, and that the latest Firestore rules are deployed.',
      };
    }
    loading = false;
    _notify();
  }

  /// Applies an edit now and saves it shortly after.
  void change(Catalog next) {
    _draft = next;
    saveError = null;
    _timer?.cancel();
    _timer = Timer(saveDelay, () => unawaited(save()));
    _notify();
  }

  void setShown(Iterable<String> keys, bool shown) =>
      change(_draft.setShown(keys, shown));

  /// Finishes when everything typed so far is stored, or has failed.
  Future<void> save() async {
    _timer?.cancel();
    _timer = null;
    while (_saving != null) {
      await _saving;
    }
    if (conflict || _draft.encode() == _savedDraft) return _notify();
    final saving = _saving = _save();
    _notify();
    await saving;
    _saving = null;
    _notify();
  }

  Future<void> _save() async {
    final data = _draft.encode();
    if (_draft.size > Catalog.maxLength) {
      saveError = 'Not saved. There is too much text. Shorten a problem.';
      return;
    }
    try {
      await service.saveDraft(
        CatalogDraft(revision: _revision + 1, data: data),
        userId: userId,
      );
      _revision++;
      _savedDraft = data;
      saveError = null;
    } on CatalogConflict {
      conflict = true;
    } catch (error) {
      debugPrint('Draft not saved: $error');
      saveError = 'Not saved. Check your connection and try again.';
    }
  }

  (Catalog, Catalog, Catalog)? _prepared;

  /// The draft as learners would get it. Kept until the draft or live changes,
  /// because the page reads it several times per edit.
  Catalog get _next {
    if (_prepared case (
      final draft,
      final live,
      final next,
    ) when identical(draft, _draft) && identical(live, _live)) {
      return next;
    }
    final next = _draft.forPublishing(_published == null ? null : _live);
    _prepared = (_draft, _live, next);
    return next;
  }

  bool get hasChanges => _next.encode() != _live.encode();

  /// What publishing will change, in words.
  List<String> get changes => describeChanges(_live, _next);

  /// Shows the draft to every learner. Returns false when it did not happen.
  Future<bool> publish(String note) async {
    if (publishing || _draft.issues.isNotEmpty) return false;
    publishing = true;
    _notify();
    try {
      await save();
      if (conflict || saveError != null) return false;
      final next = _next;
      final published = PublishedCatalog(
        version: liveVersion + 1,
        data: next.encode(),
        note: note.trim(),
        publishedAt: DateTime.now(),
      );
      await service.publish(published, userId: userId);
      _published = published;
      _live = next;
      await content.adopt(published);
      return true;
    } on CatalogConflict {
      conflict = true;
      return false;
    } catch (error) {
      debugPrint('Not published: $error');
      saveError = 'Not published. Check your connection and try again.';
      return false;
    } finally {
      publishing = false;
      _notify();
    }
  }

  /// Puts the draft back to what learners see now.
  void discard() => change(_live);

  Future<List<PublishedCatalog>> history() => service.history();

  /// Copies an earlier version into the draft, to look over and publish.
  void restore(PublishedCatalog version) =>
      change(Catalog.parse(version.data, strict: true));

  @override
  void dispose() {
    // Leaving the page keeps the last edit.
    if (_timer != null) unawaited(save());
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}

/// The names shown in the admin panel for each visibility key.
String catalogKeyName(String key, Catalog catalog) {
  final id = key.substring(key.indexOf(':') + 1);
  return switch (key) {
    CatalogKey.patterns => 'Patterns',
    CatalogKey.courses => 'Courses',
    CatalogKey.check => 'Quick interview check',
    CatalogKey.lab => 'Shop project lab',
    'course:sql' => 'Databases course',
    'course:backend' => 'Backend course',
    'course:frontend' => 'Frontend course',
    _ when key.startsWith('path:') =>
      PracticePath.all
              .where((path) => '${path.index}' == id)
              .firstOrNull
              ?.name ??
          id,
    _ when key.startsWith('problem:') =>
      catalog.problem(id)?.title ?? catalog.lesson(id)?.title ?? id,
    _ => id,
  };
}

List<String> describeChanges(Catalog from, Catalog to) {
  String list(Iterable<String> names) {
    final all = names.toList();
    return all.length <= 4
        ? all.join(', ')
        : '${all.take(3).join(', ')} and ${all.length - 3} more';
  }

  final shown = from.hidden.difference(to.hidden).toList()..sort();
  final hidden = to.hidden.difference(from.hidden).toList()..sort();
  final before = {for (final item in from.problems) item.id: item};
  final after = {for (final item in to.problems) item.id: item};
  final added = [
    for (final item in to.problems)
      if (!before.containsKey(item.id)) item,
  ];
  final edited = [
    for (final item in to.problems)
      if (before[item.id] case final old?)
        if ('${old.toJson()}' != '${item.toJson()}') item.title,
  ];
  final removed = [
    for (final item in from.problems)
      if (!after.containsKey(item.id)) item,
  ];
  return [
    if (shown.isNotEmpty)
      'Show: ${list(shown.map((key) => catalogKeyName(key, to)))}',
    if (hidden.isNotEmpty)
      'Hide: ${list(hidden.map((key) => catalogKeyName(key, to)))}',
    if (added.any((item) => item.isNew))
      'Add: ${list(added.where((item) => item.isNew).map((item) => item.title))}',
    if (edited.isNotEmpty || added.any((item) => !item.isNew))
      'Edit: ${list([...edited, ...added.where((item) => !item.isNew).map((item) => item.title)])}',
    if (removed.any((item) => item.isNew))
      'Remove: ${list(removed.where((item) => item.isNew).map((item) => item.title))}',
    if (removed.any((item) => !item.isNew))
      'Back to the original text: ${list(removed.where((item) => !item.isNew).map((item) => item.title))}',
    if (from.defaultSteps != to.defaultSteps)
      'New learners start with ${to.defaultSteps} steps',
    if (from.announcement != to.announcement)
      to.announcement.isEmpty
          ? 'Remove the announcement'
          : 'Announcement: “${to.announcement}”',
  ];
}

/// One row in the problem list.
class AdminProblem {
  const AdminProblem({
    required this.id,
    required this.title,
    required this.pattern,
    required this.difficulty,
    required this.isNew,
    required this.isEdited,
    required this.isShown,
    required this.needsGuide,
    required this.issue,
  });
  final String id, title, pattern, difficulty;
  final bool isNew, isEdited, isShown;

  /// Uses the pattern's general guidance instead of its own.
  final bool needsGuide;
  final String? issue;
}

List<AdminProblem> adminProblems(Catalog catalog) {
  final written = {for (final item in catalog.problems) item.id: item};
  AdminProblem row(String id, String title, String pattern) {
    final edit = written[id];
    return AdminProblem(
      id: id,
      title: edit?.title ?? title,
      pattern: edit?.pattern ?? pattern,
      difficulty: edit?.difficulty ?? Catalog.difficultyOf(id) ?? '',
      isNew: edit?.isNew ?? false,
      isEdited: edit != null && !edit.isNew,
      isShown: catalog.shows(CatalogKey.problem(id)),
      needsGuide: edit == null && generalGuidanceIds.contains(id),
      issue: edit?.issues.firstOrNull,
    );
  }

  return [
    for (final item in catalog.problems.reversed)
      if (item.isNew) row(item.id, item.title, item.pattern),
    for (final lesson in allLessons)
      row(lesson.id, lesson.title, lesson.pattern),
  ];
}
