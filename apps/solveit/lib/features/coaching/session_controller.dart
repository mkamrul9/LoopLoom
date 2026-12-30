import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../../data/catalog.dart';
import '../../data/session_repository.dart';
import '../../domain/lesson.dart';
import '../../domain/learner_preferences.dart';
import '../../data/code_specs.dart';
import '../../data/blind75_curriculum.dart';
import '../../data/mastery300_curriculum.dart';
import '../../data/sprint_references.dart';
import '../catalog/catalog_controller.dart';
import 'coach_provider.dart';

enum MessageKind {
  question,
  checkpoint,
  hint,
  solution,
  note,
  offlineCoach,
  feedback,
  error,
}

enum RecallConfidence { needsWork, okay, confident }

class CoachMessage {
  const CoachMessage(
    this.text, {
    this.isLearner = false,
    this.kind = MessageKind.note,
  });
  final String text;
  final bool isLearner;
  final MessageKind kind;
  Map<String, Object?> toJson() => {
    'text': text,
    'isLearner': isLearner,
    'kind': kind.name,
  };
  factory CoachMessage.fromJson(Map<String, Object?> json) => CoachMessage(
    _string(json, 'text'),
    isLearner: _boolean(json, 'isLearner'),
    kind: _enum(MessageKind.values, json['kind']),
  );
}

String _string(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) throw FormatException('Invalid $key');
  return value;
}

bool _boolean(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) throw FormatException('Invalid $key');
  return value;
}

T _enum<T extends Enum>(List<T> values, Object? name) => values.firstWhere(
  (value) => value.name == name,
  orElse: () => throw const FormatException('Unknown enum value'),
);
Map<String, Object?> _map(Object? value) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    throw const FormatException('Invalid record');
  }
  return Map<String, Object?>.from(value);
}

/// When a saved attempt last changed. Older records did not store this.
DateTime recordUpdatedAt(Map<String, Object?> record) {
  for (final key in ['updatedAt', 'completedAt', 'startedAt']) {
    if (record[key] case final String value) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed.toUtc();
    }
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}

class SessionController extends ChangeNotifier {
  SessionController(
    this.lesson, {
    required this.attemptNumber,
    String? id,
    DateTime? startedAt,
    CoachProvider? coach,
    this.pace = CoachingPace.intermediate,
    CodeLanguage initialLanguage = CodeLanguage.python,
  }) : id =
           id ??
           '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${Random.secure().nextInt(0x7fffffff).toRadixString(36)}',
       startedAt = startedAt ?? DateTime.now(),
       coach = coach ?? const DisabledCoach(),
       _language = initialLanguage {
    _messages.add(CoachMessage(question, kind: MessageKind.question));
  }
  final Lesson lesson;
  final String id;
  final int attemptNumber;
  final DateTime startedAt;
  late DateTime updatedAt = startedAt;

  /// Set while a practice screen shows this attempt; sync leaves it alone.
  bool open = false;
  final CoachProvider coach;
  final CoachingPace pace;
  CoachingStage _stage = CoachingStage.understand;
  int? _stepCount;
  late CodeLanguage _language;
  final Map<CodeLanguage, String> _drafts = {};
  final Map<CoachingStage, String> _reasoning = {};
  final Map<CoachingStage, String> _answers = {};
  final List<CoachMessage> _messages = [];
  bool _checkpointReady = false, _solutionRevealed = false, _focusView = false;
  bool _reviewing = false, _disposed = false;
  int _hintsUsed = 0, _aiReviews = 0, _offlineGuidance = 0, _revision = 0;
  DateTime? _completedAt;
  RecallConfidence? _recallConfidence;
  String _takeaway = '';

  CoachingStage get stage => _stage;
  int? get stepCount => _stepCount;
  List<CoachingStage> get learningSteps => _stepCount == 3
      ? const [
          CoachingStage.understand,
          CoachingStage.approach,
          CoachingStage.code,
        ]
      : const [
          CoachingStage.understand,
          CoachingStage.approach,
          CoachingStage.trace,
          CoachingStage.code,
          CoachingStage.reflect,
        ];
  int get currentStepNumber => _stage == CoachingStage.complete
      ? learningSteps.length
      : learningSteps.indexOf(_stage) + 1;
  bool get canChangeStepCount =>
      _stage == CoachingStage.understand &&
      _answers.isEmpty &&
      !_checkpointReady;
  CodeLanguage get language => _language;
  List<CoachMessage> get messages => List.unmodifiable(_messages);
  bool get checkpointReady => _checkpointReady;
  bool get solutionRevealed => _solutionRevealed;
  DateTime? get completedAt =>
      _completedAt ?? (_stage == CoachingStage.complete ? startedAt : null);
  RecallConfidence? get recallConfidence => _recallConfidence;
  String get reflection => _answers[CoachingStage.reflect] ?? '';
  String get takeaway => _takeaway;
  bool get focusView => _focusView;
  bool get reviewing => _reviewing;
  int get hintsUsed => _hintsUsed;
  int get aiReviews => _aiReviews;
  int get offlineGuidance => _offlineGuidance;
  bool get assisted =>
      hintsUsed > 0 || solutionRevealed || aiReviews > 0 || offlineGuidance > 0;
  bool get verifiedSolved => false;
  String get starter =>
      lesson.starters[_language] ??
      codeSpecs[lesson.id]?.starter(_language) ??
      mastery300ByLessonId[lesson.id]?.starter(_language) ??
      blind75ByLessonId[lesson.id]?.starter(_language) ??
      _language.starter;
  String get draft => _drafts[_language] ?? starter;
  String get reasoningDraft => _reasoning[_stage] ?? '';
  String get answerForReview => _stage == CoachingStage.code
      ? draft
      : reasoningDraft.trim().isNotEmpty
      ? reasoningDraft
      : _answers[_stage] ?? '';
  String get question =>
      pace.prompt(_stage, lesson.questions[_stage.index.clamp(0, 4)]);
  String get selfCheck => lesson.checks[_stage.index.clamp(0, 4)];

  void _changed() {
    _revision++;
    updatedAt = DateTime.now();
    notifyListeners();
  }

  void toggleFocus() {
    _focusView = !_focusView;
    notifyListeners();
  }

  void chooseStepCount(int? count) {
    if (!canChangeStepCount || (count != null && count != 3 && count != 5)) {
      return;
    }
    _stepCount = count;
    _changed();
  }

  void changeLanguage(CodeLanguage language) {
    _language = language;
    if (_stage == CoachingStage.code) _checkpointReady = false;
    _changed();
  }

  void saveDraft(String value) {
    _drafts[_language] = value;
    if (_stage == CoachingStage.code) _checkpointReady = false;
    _changed();
  }

  void saveReasoningDraft(String value) {
    if (reasoningDraft == value) return;
    _reasoning[_stage] = value;
    _checkpointReady = false;
    _changed();
  }

  void submit(String value) {
    if (_stage == CoachingStage.complete || value.trim().isEmpty || reviewing) {
      return;
    }
    if (_stage == CoachingStage.code &&
        (value.trim() == starter.trim() ||
            value.trim() == _language.starter.trim())) {
      return;
    }
    if (_stage == CoachingStage.code) _drafts[_language] = value;
    _answers[_stage] = value.trim();
    _reasoning[_stage] = '';
    _messages.add(CoachMessage(value.trim(), isLearner: true));
    _messages.add(
      CoachMessage(
        'Review your thinking against this checkpoint:\n\n$selfCheck',
        kind: MessageKind.checkpoint,
      ),
    );
    _checkpointReady = true;
    _changed();
  }

  void advanceAfterSelfCheck() {
    if (!_checkpointReady || _stage == CoachingStage.complete || reviewing) {
      return;
    }
    final steps = learningSteps;
    final nextIndex = steps.indexOf(_stage) + 1;
    if (nextIndex == steps.length) {
      _completedAt = DateTime.now();
      _stage = CoachingStage.complete;
    } else {
      _stage = steps[nextIndex];
    }
    _checkpointReady = false;
    _messages.add(
      CoachMessage(
        _stage == CoachingStage.complete
            ? 'Attempt complete. This is a self-review, not a verified code result.'
            : question,
        kind: MessageKind.question,
      ),
    );
    _changed();
  }

  void rateRecall(RecallConfidence value) {
    if (_stage != CoachingStage.complete || _recallConfidence == value) return;
    _recallConfidence = value;
    _changed();
  }

  void saveTakeaway(String value) {
    if (_stage != CoachingStage.complete) return;
    final next = value.trim();
    if (next.length > 500 || next == _takeaway) return;
    _takeaway = next;
    _changed();
  }

  void requestHint() {
    if (_stage == CoachingStage.complete || _hintsUsed >= lesson.hints.length) {
      return;
    }
    _messages.add(
      CoachMessage(lesson.hints[_hintsUsed++], kind: MessageKind.hint),
    );
    _changed();
  }

  /// Saves authored, problem-specific coaching without grading or changing
  /// the learner's answer, draft, or current step.
  void addOfflineGuidance(String text) {
    final guidance = text.trim();
    if (_stage == CoachingStage.complete || guidance.isEmpty) {
      return;
    }
    _messages.add(CoachMessage(guidance, kind: MessageKind.offlineCoach));
    _offlineGuidance++;
    _changed();
  }

  void revealSolution() {
    if (_solutionRevealed || reviewing) return;
    _solutionRevealed = true;
    _messages.add(
      CoachMessage(
        'Solution explanation\n\n${lesson.explanation}',
        kind: MessageKind.solution,
      ),
    );
    _changed();
  }

  Future<void> reviewWithCoach() async {
    final answer = answerForReview.trim();
    if (reviewing ||
        _stage == CoachingStage.complete ||
        answer.isEmpty ||
        (_stage == CoachingStage.code && answer == _language.starter.trim())) {
      return;
    }
    final revision = _revision;
    _reviewing = true;
    notifyListeners();
    try {
      final review = await coach.review({
        'lesson_id': lesson.id,
        'stage': stage.name,
        'language': language.name,
        'answer': answer,
        'previous_answers': _messages
            .where((message) => message.isLearner)
            .map((message) => message.text)
            .toList()
            .reversed
            .take(4)
            .map(
              (answer) =>
                  answer.length > 2000 ? answer.substring(0, 2000) : answer,
            )
            .toList(),
        'conversation': _messages
            .where(
              (message) =>
                  message.isLearner || message.kind == MessageKind.feedback,
            )
            .toList()
            .reversed
            .take(4)
            .toList()
            .reversed
            .map(
              (message) => {
                'role': message.isLearner ? 'learner' : 'coach',
                'text': message.text.length > 600
                    ? message.text.substring(0, 600)
                    : message.text,
              },
            )
            .toList(),
        'lesson_context': {
          'title': lesson.title,
          'pattern': lesson.pattern,
          'summary': lesson.summary,
          'statement': lesson.statement,
          'example': lesson.example,
          'constraints': lesson.constraints,
          'question': question,
          'self_check': selfCheck,
          'pace': pace.name,
        },
      });
      if (_disposed || revision != _revision) return;
      _messages.add(CoachMessage(answer, isLearner: true));
      _messages.add(
        CoachMessage(
          '${review.feedback}\n\n${review.question}',
          kind: MessageKind.feedback,
        ),
      );
      _aiReviews++;
      // Model feedback never approves a checkpoint or establishes a solve.
    } on CoachUnavailable catch (error) {
      if (!_disposed && revision == _revision) {
        _messages.add(CoachMessage(error.message, kind: MessageKind.error));
      }
    } catch (_) {
      if (!_disposed && revision == _revision) {
        _messages.add(
          const CoachMessage(
            'The AI coach could not reply. Your draft is saved. Use offline review to continue.',
            kind: MessageKind.error,
          ),
        );
      }
    } finally {
      _reviewing = false;
      if (!_disposed) notifyListeners();
    }
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': 1,
    'id': id,
    'lessonId': lesson.id,
    'attemptNumber': attemptNumber,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'completedAt': _completedAt?.toUtc().toIso8601String(),
    'recallConfidence': _recallConfidence?.name,
    'takeaway': _takeaway,
    'stage': stage.name,
    'stepCount': _stepCount,
    'language': language.name,
    'pace': pace.name,
    'drafts': _drafts.map((key, value) => MapEntry(key.name, value)),
    'reasoning': _reasoning.map((key, value) => MapEntry(key.name, value)),
    'answers': _answers.map((key, value) => MapEntry(key.name, value)),
    'checkpointReady': checkpointReady,
    'solutionRevealed': solutionRevealed,
    'focusView': focusView,
    'hintsUsed': hintsUsed,
    'aiReviews': aiReviews,
    'offlineGuidance': offlineGuidance,
    'messages': _messages.map((message) => message.toJson()).toList(),
  };

  factory SessionController.restore(
    Lesson lesson,
    Map<String, Object?> json, {
    CoachProvider? coach,
  }) {
    if (json['schemaVersion'] != 1 ||
        json['lessonId'] != lesson.id ||
        json['attemptNumber'] is! int ||
        (json['attemptNumber'] as int) < 1 ||
        json['hintsUsed'] is! int ||
        (json['hintsUsed'] as int) < 0 ||
        (json['hintsUsed'] as int) > 100 ||
        json['aiReviews'] is! int ||
        (json['aiReviews'] as int) < 0 ||
        (json.containsKey('offlineGuidance') &&
            (json['offlineGuidance'] is! int ||
                (json['offlineGuidance'] as int) < 0)) ||
        (json.containsKey('takeaway') && json['takeaway'] is! String) ||
        (json.containsKey('stepCount') &&
            json['stepCount'] != null &&
            json['stepCount'] != 3 &&
            json['stepCount'] != 5) ||
        (json['completedAt'] != null && json['completedAt'] is! String) ||
        json['messages'] is! List ||
        (json['messages'] as List).isEmpty) {
      throw const FormatException('Invalid session');
    }
    final session = SessionController(
      lesson,
      attemptNumber: json['attemptNumber'] as int,
      id: _string(json, 'id'),
      startedAt: DateTime.parse(_string(json, 'startedAt')).toLocal(),
      coach: coach,
      pace: LearnerPreferences.fromJson({'pace': json['pace']}).pace,
      initialLanguage: _enum(CodeLanguage.values, json['language']),
    );
    session._stage = _enum(CoachingStage.values, json['stage']);
    session._stepCount = json.containsKey('stepCount')
        ? json['stepCount'] as int?
        : 5;
    if (json['completedAt'] case final String completedAt) {
      session._completedAt = DateTime.parse(completedAt).toLocal();
    }
    session.updatedAt = recordUpdatedAt(json).toLocal();
    if (json['recallConfidence'] case final String confidence) {
      session._recallConfidence = _enum(RecallConfidence.values, confidence);
    }
    if (json['takeaway'] case final String takeaway) {
      if (takeaway.length > 500) {
        throw const FormatException('Invalid takeaway');
      }
      session._takeaway = takeaway;
    }
    session._language = _enum(CodeLanguage.values, json['language']);
    session._checkpointReady = _boolean(json, 'checkpointReady');
    session._solutionRevealed = _boolean(json, 'solutionRevealed');
    session._focusView = _boolean(json, 'focusView');
    // An edit to the problem may have removed a hint since.
    session._hintsUsed = min(json['hintsUsed'] as int, lesson.hints.length);
    session._aiReviews = json['aiReviews'] as int;
    session._offlineGuidance = json['offlineGuidance'] as int? ?? 0;
    for (final entry in _map(json['drafts']).entries) {
      session._drafts[_enum(CodeLanguage.values, entry.key)] = _string({
        'value': entry.value,
      }, 'value');
    }
    for (final entry in _map(json['reasoning']).entries) {
      session._reasoning[_enum(CoachingStage.values, entry.key)] = _string({
        'value': entry.value,
      }, 'value');
    }
    for (final entry in _map(json['answers']).entries) {
      session._answers[_enum(CoachingStage.values, entry.key)] = _string({
        'value': entry.value,
      }, 'value');
    }
    session._messages
      ..clear()
      ..addAll(
        (json['messages'] as List).map(
          (message) => CoachMessage.fromJson(_map(message)),
        ),
      );
    if (session.stage == CoachingStage.complete && session.checkpointReady) {
      throw const FormatException('Invalid completed checkpoint');
    }
    return session;
  }
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class WorkbookBackupPlan {
  WorkbookBackupPlan._(
    this._records,
    this.existing,
    this.savedLessonIds,
    this.unlockedReferenceIds,
    this.pointsBalance,
    this.studyPreferences,
  );
  final List<Map<String, Object?>> _records;
  final int existing;
  final Set<String> savedLessonIds;
  final Set<String> unlockedReferenceIds;
  final int? pointsBalance;
  final LearnerPreferences? studyPreferences;
  int get total => _records.length;
  int get additions => total - existing;
}

class BackupImportResult {
  const BackupImportResult(
    this.added,
    this.skipped,
    this.savedAdded,
    this.savedFailed,
  );
  final int added, skipped;
  final int savedAdded;
  final bool savedFailed;
}

class ReviewAssignment {
  const ReviewAssignment({
    required this.lesson,
    required this.dueAt,
    required this.intervalDays,
    required this.completedAttempts,
  });

  final Lesson lesson;
  final DateTime dueAt;
  final int intervalDays;
  final int completedAttempts;

  bool isDueAt(DateTime now) => !dueAt.isAfter(now);
}

class PracticeStore extends ChangeNotifier {
  PracticeStore({
    SessionRepository? repository,
    CoachProvider? coach,
    CatalogController? catalog,
  }) : repository = repository ?? MemorySessionRepository(),
       coach = coach ?? const DisabledCoach(),
       content = catalog ?? CatalogController() {
    content.addListener(_contentChanged);
  }
  final SessionRepository repository;

  /// Decides which problems and sections exist and are visible.
  final CatalogController content;
  Catalog get catalog => content.current;
  List<Lesson> get lessons => catalog.lessons;
  final CoachProvider coach;
  LearnerPreferences preferences = const LearnerPreferences();
  bool preferencesSaving = false;
  bool preferencesSaveFailed = false;
  Future<void>? _preferencesWrite;
  final List<SessionController> _sessions = [];
  final Map<String, Map<String, Object?>> _pending = {};
  final Map<String, Map<String, Object?>> _unavailableRecords = {};
  final Set<String> _deleting = {};
  Timer? _timer;
  Future<void>? _saving, _closing;
  bool _disposed = false;
  bool _clearing = false;
  bool saveFailed = false;
  bool saveConflict = false;
  int unavailableAttempts = 0, _nextAttempt = 1;
  List<SessionController> get sessions => List.unmodifiable(_sessions.reversed);
  bool get saving =>
      _saving != null || _pending.isNotEmpty || preferencesSaving;
  SessionController? get latestIncomplete =>
      sessions.where((s) => s.stage != CoachingStage.complete).firstOrNull;
  int get selfReviewed => _sessions
      .where((s) => s.stage == CoachingStage.complete)
      .map((s) => s.lesson.id)
      .toSet()
      .length;
  bool isSaved(Lesson lesson) => preferences.savedLessonIds.contains(lesson.id);

  Future<bool> unlockReferenceCode(String lessonId) async {
    if (!sprintReferences.containsKey(lessonId)) return false;
    if (preferences.unlockedReferenceIds.contains(lessonId)) return true;
    if (preferences.pointsBalance < 10) return false;
    final previous = preferences;
    final next = previous.copyWith(
      pointsBalance: previous.pointsBalance - 10,
      unlockedReferenceIds: {...previous.unlockedReferenceIds, lessonId},
    );
    try {
      await updatePreferences(next);
      return true;
    } catch (_) {
      if (identical(preferences, next)) {
        preferences = previous;
        notifyListeners();
      }
      return false;
    }
  }

  Future<void> toggleSaved(Lesson lesson) async {
    final next = {...preferences.savedLessonIds};
    if (!next.remove(lesson.id)) next.add(lesson.id);
    await updatePreferences(preferences.copyWith(savedLessonIds: next));
  }

  Future<void> setEssentialsLessonComplete(String id, bool complete) async {
    if (id.isEmpty || id.length > 100) throw ArgumentError.value(id, 'id');
    final next = {...preferences.completedEssentialsLessonIds};
    if (complete) {
      next.add(id);
    } else {
      next.remove(id);
    }
    await updatePreferences(
      preferences.copyWith(completedEssentialsLessonIds: next),
    );
  }

  Future<void> saveEssentialsResponse(String id, String response) async {
    if (id.isEmpty || id.length > 100) throw ArgumentError.value(id, 'id');
    final answer = response.trim();
    if (answer.length > 4000) throw ArgumentError.value(response, 'response');
    final next = {...preferences.essentialsResponses};
    if (answer.isEmpty) {
      next.remove(id);
    } else {
      next[id] = answer;
    }
    await updatePreferences(preferences.copyWith(essentialsResponses: next));
  }

  List<ReviewAssignment> get reviewSchedule {
    const intervals = [1, 3, 7, 14];
    final completedByLesson = <String, List<SessionController>>{};
    for (final session in _sessions) {
      if (session.stage == CoachingStage.complete) {
        completedByLesson.putIfAbsent(session.lesson.id, () => []).add(session);
      }
    }
    final assignments = <ReviewAssignment>[];
    for (final attempts in completedByLesson.values) {
      if (!catalog.showsProblem(attempts.first.lesson.id)) continue;
      attempts.sort((a, b) => a.completedAt!.compareTo(b.completedAt!));
      final latest = attempts.last;
      if (_sessions.any(
        (session) =>
            session.lesson.id == latest.lesson.id &&
            session.stage != CoachingStage.complete,
      )) {
        continue;
      }
      final intervalIndex = (attempts.length - 1)
          .clamp(0, intervals.length - 1)
          .toInt();
      final intervalDays = switch (latest.recallConfidence) {
        RecallConfidence.needsWork => 1,
        RecallConfidence.confident =>
          intervals[(intervalIndex + 1).clamp(0, intervals.length - 1).toInt()],
        _ => intervals[intervalIndex],
      };
      assignments.add(
        ReviewAssignment(
          lesson: latest.lesson,
          dueAt: latest.completedAt!.add(Duration(days: intervalDays)),
          intervalDays: intervalDays,
          completedAttempts: attempts.length,
        ),
      );
    }
    assignments.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    return List.unmodifiable(assignments);
  }

  List<ReviewAssignment> dueReviewsAt(DateTime now) =>
      reviewSchedule.where((assignment) => assignment.isDueAt(now)).toList();

  static Future<PracticeStore> load(
    SessionRepository repository,
    List<Lesson> lessons, {
    CoachProvider? coach,
    CatalogController? catalog,
  }) async {
    final store = PracticeStore(
      repository: repository,
      coach: coach,
      catalog: catalog,
    );
    final savedPreferences = await repository.loadPreferences();
    if (savedPreferences != null) {
      store.preferences = LearnerPreferences.fromJson(savedPreferences);
    }
    for (final json in await repository.load()) {
      if (json['attemptNumber'] case final int number) {
        store._nextAttempt = max(store._nextAttempt, number + 1);
      }
      try {
        final lesson = lessons
            .where((lesson) => lesson.id == json['lessonId'])
            .firstOrNull;
        if (lesson == null) {
          throw const FormatException('Unknown lesson version');
        }
        final session = SessionController.restore(
          lesson,
          json,
          coach: store.coach,
        );
        store._attach(session);
      } on FormatException {
        store.unavailableAttempts++;
        if (json['id'] case final String id) {
          store._unavailableRecords[id] = Map.of(json)..remove('_writeVersion');
        }
      }
    }
    store._sessions.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    return store;
  }

  void _attach(SessionController session) {
    _sessions.add(session);
    session.addListener(() => _scheduleSave(session));
  }

  /// Opens attempts on problems that this device only now knows about.
  void _contentChanged() {
    if (_disposed) return;
    for (final MapEntry(key: id, value: record)
        in _unavailableRecords.entries.toList()) {
      final lessonId = record['lessonId'];
      final lesson = lessonId is String ? catalog.lesson(lessonId) : null;
      if (lesson == null) continue;
      try {
        _attach(SessionController.restore(lesson, record, coach: coach));
        _unavailableRecords.remove(id);
      } on FormatException {
        // Still unreadable. The saved record stays as it is.
      }
    }
    unavailableAttempts = _unavailableRecords.length;
    _sessions.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    notifyListeners();
  }

  /// Every saved attempt, including ones this version cannot open.
  Map<String, Map<String, Object?>> get syncRecords => {
    for (final session in _sessions) session.id: session.toJson(),
    ..._unavailableRecords,
  };

  bool isOpen(String id) =>
      _sessions.any((session) => session.id == id && session.open);

  /// Applies attempts another device saved or deleted. The caller has already
  /// decided that these are newer than the local copies.
  Future<void> applyRemote({
    required Map<String, Map<String, Object?>> records,
    required Set<String> deletedIds,
    required List<Lesson> lessons,
  }) async {
    await flush();
    if (saveFailed || _disposed) {
      throw StateError('Save the current workbook before syncing.');
    }
    // Check everything before writing anything.
    final opened = <String, SessionController?>{};
    for (final MapEntry(key: id, value: record) in records.entries) {
      final lesson = lessons
          .where((item) => item.id == record['lessonId'])
          .firstOrNull;
      try {
        opened[id] = lesson == null
            ? null
            : SessionController.restore(lesson, record, coach: coach);
      } on FormatException {
        opened[id] = null;
      }
    }
    if (records.isNotEmpty) await repository.restoreDeleted(records);
    for (final id in deletedIds.intersection(_recordIds)) {
      await repository.deleteSession(id);
    }
    _sessions.removeWhere(
      (session) =>
          records.containsKey(session.id) || deletedIds.contains(session.id),
    );
    _unavailableRecords.removeWhere(
      (id, _) => records.containsKey(id) || deletedIds.contains(id),
    );
    for (final MapEntry(key: id, value: session) in opened.entries) {
      if (session == null) {
        _unavailableRecords[id] = records[id]!;
      } else {
        _attach(session);
      }
      if (records[id]!['attemptNumber'] case final int number) {
        _nextAttempt = max(_nextAttempt, number + 1);
      }
    }
    unavailableAttempts = _unavailableRecords.length;
    _sessions.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    notifyListeners();
  }

  Set<String> get _recordIds => {
    ..._sessions.map((session) => session.id),
    ..._unavailableRecords.keys,
  };

  /// Captures this window's workbook, including pending edits, without rebasing
  /// the repository's stale-write protection by reading it again.
  String exportBackup() => const JsonEncoder.withIndent('  ').convert({
    'format': 'solveit-workbook',
    'version': 1,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'savedLessonIds': preferences.savedLessonIds.toList()..sort(),
    'unlockedReferenceIds': preferences.unlockedReferenceIds.toList()..sort(),
    'pointsBalance': preferences.pointsBalance,
    'studyPreferences': {
      'pace': preferences.pace.name,
      'preferredLanguage': preferences.preferredLanguage.name,
      'appearance': preferences.appearance.name,
      'textScale': preferences.textScale,
      'displayName': preferences.displayName,
      'targetRole': preferences.targetRole,
      'experienceLevel': preferences.experienceLevel?.name,
      'onboardingSeen': preferences.onboardingSeen,
      'weeklyGoalDays': preferences.weeklyGoalDays,
      'dailyGoalMinutes': preferences.dailyGoalMinutes,
      'selectedTrack': preferences.selectedTrack,
      'targetInterviewDate': preferences.targetInterviewDate?.toIso8601String(),
      'diagnosticCompletedAt': preferences.diagnosticCompletedAt
          ?.toIso8601String(),
      'diagnosticScores': preferences.diagnosticScores,
      'diagnosticAnswers': preferences.diagnosticAnswers,
      'completedEssentialsLessonIds':
          preferences.completedEssentialsLessonIds.toList()..sort(),
      'essentialsResponses': preferences.essentialsResponses,
    },
    'sessions': [
      ..._sessions.map((session) => session.toJson()),
      ..._unavailableRecords.values,
    ],
  });

  WorkbookBackupPlan inspectBackup(String text, List<Lesson> lessons) {
    if (text.length > 2000000 || utf8.encode(text).length > 2000000) {
      throw const FormatException('Backup must be smaller than 2 MB.');
    }
    // Bound nesting before decoding untrusted JSON.
    var depth = 0;
    var quoted = false;
    var escaped = false;
    for (final char in text.codeUnits) {
      if (quoted) {
        if (escaped) {
          escaped = false;
        } else if (char == 92) {
          escaped = true;
        } else if (char == 34) {
          quoted = false;
        }
      } else if (char == 34) {
        quoted = true;
      } else if (char == 123 || char == 91) {
        if (++depth > 64) {
          throw const FormatException('Backup is too deeply nested.');
        }
      } else if (char == 125 || char == 93) {
        depth--;
      }
    }
    final data = _map(jsonDecode(text));
    if (data['format'] != 'solveit-workbook' ||
        data['version'] != 1 ||
        data['sessions'] is! List) {
      throw const FormatException(
        'Use a Reasonmint workbook backup (version 1).',
      );
    }
    final rows = data['sessions'] as List;
    final rawSaved = data['savedLessonIds'];
    final rawUnlocked = data['unlockedReferenceIds'];
    final rawPoints = data['pointsBalance'];
    final rawStudyPreferences = data['studyPreferences'];
    if (rawSaved != null &&
        (rawSaved is! List ||
            rawSaved.length > 500 ||
            rawSaved.any(
              (id) => id is! String || id.isEmpty || id.length > 200,
            ))) {
      throw const FormatException('Invalid saved problems in backup.');
    }
    final savedIds = <String>{};
    if (rawSaved is List) savedIds.addAll(rawSaved.cast<String>());
    if (rawUnlocked != null &&
        (rawUnlocked is! List ||
            rawUnlocked.length > sprintReferences.length ||
            rawUnlocked.any(
              (id) => id is! String || !sprintReferences.containsKey(id),
            ))) {
      throw const FormatException('Invalid reference unlocks in backup.');
    }
    if (rawPoints != null &&
        (rawPoints is! int || rawPoints < 0 || rawPoints > 1000000000)) {
      throw const FormatException('Invalid study points in backup.');
    }
    final unlockedIds = rawUnlocked is List
        ? rawUnlocked.cast<String>().toSet()
        : <String>{};
    LearnerPreferences? studyPreferences;
    if (rawStudyPreferences != null) {
      final raw = _map(rawStudyPreferences);
      if (raw['displayName'] is! String ||
          (raw['displayName'] as String).length > 80 ||
          raw['targetRole'] is! String ||
          (raw['targetRole'] as String).length > 120) {
        throw const FormatException('Invalid study preferences in backup.');
      }
      studyPreferences = LearnerPreferences.fromJson(raw);
    }
    if (rows.length > 500) {
      throw const FormatException('A backup can contain at most 500 attempts.');
    }
    final ids = <String>{};
    final records = <Map<String, Object?>>[];
    for (final row in rows) {
      final record = _map(row)..remove('_writeVersion');
      final id = _string(record, 'id');
      if (id.isEmpty ||
          id.length > 200 ||
          !ids.add(id) ||
          record['schemaVersion'] is! int ||
          record['lessonId'] is! String) {
        throw const FormatException(
          'Backup contains an invalid or repeated attempt ID.',
        );
      }
      final lesson = lessons
          .where((item) => item.id == record['lessonId'])
          .firstOrNull;
      if (lesson != null && record['schemaVersion'] == 1) {
        final checked = SessionController.restore(lesson, record);
        records.add(checked.toJson());
        checked.dispose();
      } else {
        records.add(record); // Keep future/unknown content without opening it.
      }
    }
    return WorkbookBackupPlan._(
      records,
      ids.intersection(_recordIds).length,
      savedIds,
      unlockedIds,
      rawPoints as int?,
      studyPreferences,
    );
  }

  Future<BackupImportResult> importBackup(
    WorkbookBackupPlan plan,
    List<Lesson> lessons, {
    bool restoreStudyPreferences = false,
  }) async {
    await flush();
    if (saveFailed || _disposed) {
      throw StateError('Save your current workbook before restoring a backup.');
    }
    final existing = _recordIds;
    final additions = {
      for (final row in plan._records)
        if (!existing.contains(row['id'])) row['id'] as String: row,
    };
    if (additions.isNotEmpty) {
      // Repository implementations commit all attempt additions before the UI changes.
      await repository.restoreDeleted(additions);
    }
    for (final row in additions.values) {
      final lesson = lessons
          .where((item) => item.id == row['lessonId'])
          .firstOrNull;
      if (lesson != null && row['schemaVersion'] == 1) {
        _attach(SessionController.restore(lesson, row, coach: coach));
      } else {
        _unavailableRecords[row['id'] as String] = row;
        unavailableAttempts++;
      }
      if (row['attemptNumber'] case final int number) {
        _nextAttempt = max(_nextAttempt, number + 1);
      }
    }
    _sessions.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    notifyListeners();
    final newSaved = plan.savedLessonIds.difference(preferences.savedLessonIds);
    final newUnlocked = plan.unlockedReferenceIds.difference(
      preferences.unlockedReferenceIds,
    );
    final restoredPoints = plan.pointsBalance == null
        ? preferences.pointsBalance
        : min(preferences.pointsBalance, plan.pointsBalance!);
    var savedFailed = false;
    if (newSaved.isNotEmpty ||
        newUnlocked.isNotEmpty ||
        restoredPoints != preferences.pointsBalance ||
        (restoreStudyPreferences && plan.studyPreferences != null)) {
      try {
        var next = preferences.copyWith(
          savedLessonIds: {...preferences.savedLessonIds, ...newSaved},
          unlockedReferenceIds: {
            ...preferences.unlockedReferenceIds,
            ...newUnlocked,
          },
          pointsBalance: restoredPoints,
        );
        final study = restoreStudyPreferences ? plan.studyPreferences : null;
        if (study != null) {
          next = next.copyWith(
            pace: study.pace,
            preferredLanguage: study.preferredLanguage,
            appearance: study.appearance,
            textScale: study.textScale,
            displayName: study.displayName,
            targetRole: study.targetRole,
            experienceLevel: study.experienceLevel,
            clearExperienceLevel: study.experienceLevel == null,
            onboardingSeen: study.onboardingSeen,
            weeklyGoalDays: study.weeklyGoalDays,
            dailyGoalMinutes: study.dailyGoalMinutes,
            selectedTrack: study.selectedTrack,
            targetInterviewDate: study.targetInterviewDate,
            clearTargetInterviewDate: study.targetInterviewDate == null,
            diagnosticCompletedAt: study.diagnosticCompletedAt,
            clearDiagnosticResult: study.diagnosticCompletedAt == null,
            diagnosticScores: study.diagnosticScores,
            diagnosticAnswers: study.diagnosticAnswers,
            completedEssentialsLessonIds: study.completedEssentialsLessonIds,
            essentialsResponses: study.essentialsResponses,
          );
        }
        await updatePreferences(next);
      } catch (_) {
        savedFailed = true;
      }
    }
    return BackupImportResult(
      additions.length,
      plan.total - additions.length,
      savedFailed ? 0 : newSaved.length,
      savedFailed,
    );
  }

  void _scheduleSave(SessionController session) {
    if (_disposed ||
        _clearing ||
        _deleting.contains(session.id) ||
        !_sessions.contains(session)) {
      return;
    }
    _pending[session.id] = session.toJson();
    saveFailed = false;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 250), () => unawaited(flush()));
    notifyListeners();
  }

  Future<void> deleteAttempt(String id) async {
    if (!_deleting.add(id)) return;
    try {
      await flush();
      if (saveFailed) {
        throw StateError('Save your workbook before deleting an attempt.');
      }
      final session = _sessions.where((item) => item.id == id).firstOrNull;
      if (session == null) return;
      await repository.deleteSession(id);
      _pending.remove(id);
      _sessions.remove(session);
      session.dispose();
      notifyListeners();
    } finally {
      _deleting.remove(id);
    }
  }

  /// Steps for a new attempt: what the learner used last time, otherwise the
  /// published default.
  int stepsFor(SessionController session) =>
      sessions
          .where((item) => item.id != session.id)
          .map((item) => item.stepCount)
          .nonNulls
          .firstOrNull ??
      catalog.defaultSteps;

  SessionController startOrResume(Lesson lesson) {
    if (_clearing) throw StateError('The workbook is being cleared.');
    for (final session in sessions) {
      if (session.lesson.id == lesson.id &&
          session.stage != CoachingStage.complete) {
        return session;
      }
    }
    final session = SessionController(
      lesson,
      attemptNumber: _nextAttempt++,
      coach: coach,
      pace: preferences.pace,
      initialLanguage: preferences.preferredLanguage,
    );
    _attach(session);
    _scheduleSave(session);
    return session;
  }

  Future<void> updatePreferences(LearnerPreferences value) async {
    if (_clearing) throw StateError('The workbook is being cleared.');
    preferences = value;
    preferencesSaving = true;
    preferencesSaveFailed = false;
    notifyListeners();
    final previous = _preferencesWrite;
    final write = () async {
      if (previous != null) {
        try {
          await previous;
        } catch (_) {
          // A newer explicit save is allowed to recover from a failed write.
        }
      }
      await repository.savePreferences(value.toJson());
    }();
    _preferencesWrite = write;
    try {
      await write;
    } catch (_) {
      if (!identical(_preferencesWrite, write)) return;
      preferencesSaveFailed = true;
      rethrow;
    } finally {
      if (identical(_preferencesWrite, write)) {
        preferencesSaving = false;
        notifyListeners();
      }
    }
  }

  Future<void> retrySave() async {
    if (preferencesSaveFailed) await updatePreferences(preferences);
    if (saveFailed) await flush();
  }

  Future<void> clearLocalWorkbook() async {
    if (_clearing) return;
    _clearing = true;
    _timer?.cancel();
    try {
      await flush();
      try {
        await _preferencesWrite;
      } catch (_) {
        // Deletion is still allowed when the previous preference save failed.
      }
      await repository.clearAll();
      _pending.clear();
      _unavailableRecords.clear();
      _deleting.clear();
      for (final session in _sessions) {
        session.dispose();
      }
      _sessions.clear();
      _nextAttempt = 1;
      unavailableAttempts = 0;
      preferences = const LearnerPreferences();
      preferencesSaving = false;
      preferencesSaveFailed = false;
      saveFailed = false;
      saveConflict = false;
      notifyListeners();
    } finally {
      _clearing = false;
    }
  }

  Future<void> flush() {
    _timer?.cancel();
    if (_saving != null) return _saving!;
    if (_pending.isEmpty) return Future.value();
    saveFailed = false;
    _saving = _writePending();
    if (!_disposed) notifyListeners();
    return _saving!;
  }

  Future<void> _writePending() async {
    try {
      while (_pending.isNotEmpty) {
        final batch = Map<String, Map<String, Object?>>.from(_pending);
        _pending.clear();
        try {
          await Future.sync(() => repository.saveAll(batch));
        } catch (error) {
          for (final entry in batch.entries) {
            _pending.putIfAbsent(entry.key, () => entry.value);
          }
          saveFailed = true;
          saveConflict = error is SessionWriteConflict;
          break;
        }
      }
      if (!saveFailed) saveConflict = false;
    } finally {
      _saving = null;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> close() => _closing ??= _close();
  Future<void> _close() async {
    _disposed = true;
    content.removeListener(_contentChanged);
    _timer?.cancel();
    await flush();
    try {
      await _preferencesWrite;
    } catch (_) {
      // A failed preference write must not prevent workbook shutdown.
    }
    await repository.close();
    coach.close();
  }

  @override
  void dispose() {
    unawaited(close());
    for (final session in _sessions) {
      session.dispose();
    }
    super.dispose();
  }
}
