import 'dart:async';
import 'dart:math' show max;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'data/blind75_curriculum.dart';
import 'data/code_specs.dart';
import 'data/daily_practice_plan.dart';
import 'data/mastery300_curriculum.dart';
import 'data/catalog.dart';
import 'data/practice_paths.dart';
import 'data/interview_sprints.dart';
import 'data/path_recommendation.dart';
import 'data/sprint_references.dart';
import 'domain/learner_preferences.dart';
import 'domain/lesson.dart';
import 'features/coaching/interview_diagnostic_screen.dart';
import 'features/coaching/practice_screen.dart';
import 'features/coaching/session_controller.dart';
import 'features/account/account_controller.dart';
import 'features/account/account_screen.dart';
import 'features/admin/admin_screen.dart';
import 'features/catalog/catalog_service.dart';
import 'features/coaching/firebase_runtime_config.dart';
import 'features/essentials/software_essentials.dart';
import 'features/essentials/shop_lab.dart';
import 'features/essentials/essentials_catalog.dart';
import 'features/essentials/engineering_course.dart';
import 'features/essentials/engineering_lesson_screen.dart';
import 'features/essentials/sql_course.dart';
import 'features/essentials/sql_lesson_screen.dart';
import 'features/patterns/pattern_library.dart';
import 'ui/app_theme.dart';
import 'ui/save_status.dart';
import 'ui/takeaway_dialog.dart';
import 'ui/workbook_bootstrap.dart';
import 'ui/backup_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/onboarding_screen.dart';
import 'ui/feedback_screen.dart';
import 'ui/readable_surface.dart';

CustomTransitionPage<T> _studyPage<T>(
  GoRouterState state,
  Widget child,
) => CustomTransitionPage<T>(
  key: state.pageKey,
  child: child,
  transitionDuration: const Duration(milliseconds: 190),
  reverseTransitionDuration: const Duration(milliseconds: 150),
  transitionsBuilder: (context, animation, secondaryAnimation, child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, .025), end: Offset.zero)
            .animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
        child: child,
      ),
    );
  },
);

class ReasonmintApp extends StatefulWidget {
  const ReasonmintApp({
    super.key,
    this.store,
    this.initialLocation,
    this.createAccount,
  });
  final PracticeStore? store;
  final String? initialLocation;

  /// Replaces the Firebase account in tests.
  final AccountController Function(PracticeStore store)? createAccount;

  @override
  State<ReasonmintApp> createState() => _ReasonmintAppState();
}

class _ReasonmintAppState extends State<ReasonmintApp>
    with WidgetsBindingObserver {
  ThemeMode _themeMode = ThemeMode.system;
  PracticeStore? _observedStore;
  PracticeStore? _routerStore;
  GoRouter? _router;
  AccountController? _account;

  ThemeMode _modeFor(AppearancePreference preference) => switch (preference) {
    AppearancePreference.system => ThemeMode.system,
    AppearancePreference.light => ThemeMode.light,
    AppearancePreference.dark => ThemeMode.dark,
  };

  void _observeStore(PracticeStore store) {
    if (identical(_observedStore, store)) return;
    final previousStore = _observedStore;
    previousStore?.removeListener(_syncTheme);
    _observedStore = store;
    _account?.dispose();
    _account =
        widget.createAccount?.call(store) ??
        (FirebaseRuntimeConfig.isConfigured
            ? AccountController(
                store: store,
                checkAdmin: const FirestoreCatalog().isAdmin,
              )
            : null);
    _themeMode = _modeFor(store.preferences.appearance);
    store.addListener(_syncTheme);
    if (previousStore != null) {
      previousStore.dispose();
    }
    // Practice never waits for this. A newer catalog appears when it arrives.
    unawaited(store.content.refresh());
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_observedStore?.content.refresh());
    }
  }

  GoRouter _routerFor(PracticeStore store) {
    if (identical(_routerStore, store) && _router != null) return _router!;
    _router?.dispose();
    _routerStore = store;
    const tabLocations = [
      '/learn',
      '/patterns',
      '/essentials',
      '/roadmaps',
      '/history',
    ];
    const practiceNames = [
      'practice-learn',
      'practice-patterns',
      'practice-essentials',
      'practice-roadmaps',
      'practice-history',
    ];
    GoRoute practiceRoute(String name) => GoRoute(
      path: 'problem/:lessonId',
      name: name,
      pageBuilder: (context, state) {
        final lesson = store.catalog.lesson(state.pathParameters['lessonId']);
        // A hidden problem still opens for someone who has work on it.
        if (lesson == null ||
            (!store.catalog.showsProblem(lesson.id) &&
                !store.sessions.any((item) => item.lesson.id == lesson.id))) {
          return _studyPage<void>(state, const _RouteNotFound());
        }
        final attemptId = state.uri.queryParameters['attempt'];
        final session =
            store.sessions.where((item) => item.id == attemptId).firstOrNull ??
            store.startOrResume(lesson);
        return _studyPage<void>(
          state,
          PracticeScreen(session: session, store: store),
        );
      },
    );

    _router = GoRouter(
      initialLocation: widget.initialLocation,
      overridePlatformDefaultLocation: widget.initialLocation != null,
      routes: [
        GoRoute(path: '/', redirect: (_, _) => '/learn'),
        GoRoute(
          path: '/problem/:lessonId',
          redirect: (_, state) {
            final lessonId = state.pathParameters['lessonId'] ?? '';
            final query = state.uri.hasQuery ? '?${state.uri.query}' : '';
            return '/learn/problem/${Uri.encodeComponent(lessonId)}$query';
          },
        ),
        ShellRoute(
          builder: (context, state, child) {
            final path = state.uri.path;
            final selected = path.startsWith('/patterns')
                ? 1
                : path.startsWith('/essentials')
                ? 2
                : path.startsWith('/roadmaps')
                ? 3
                : path.startsWith('/history')
                ? 4
                : 0;
            final isTabRoot =
                path == '/learn' ||
                path == '/patterns' ||
                path == '/essentials' ||
                path == '/roadmaps' ||
                path == '/history';
            return LearningHome(
              store: store,
              closeStoreOnDispose: false,
              initialSelected: selected,
              routeChild: isTabRoot ? null : child,
              onTabSelected: (index) => context.go(tabLocations[index]),
              onOpenLesson: (lesson) => context.pushNamed(
                practiceNames[selected],
                pathParameters: {'lessonId': lesson.id},
              ),
              onOpenAttempt: (session) => context.pushNamed(
                practiceNames[selected],
                pathParameters: {'lessonId': session.lesson.id},
                queryParameters: {'attempt': session.id},
              ),
              onOpenEssentialsCourse: (course) => context.pushNamed(
                'essentials-course',
                pathParameters: {'courseId': course.id},
              ),
              onOpenShopLab: () => context.pushNamed('shop-lab'),
              onOpenEssentialsLesson: (courseId, lessonId) => context.pushNamed(
                courseId == 'sql' ? 'sql-lesson' : 'engineering-lesson',
                pathParameters: {
                  'lessonId': lessonId,
                  if (courseId != 'sql') 'courseId': courseId,
                },
              ),
              onOpenDiagnostic: () => context.pushNamed<Lesson>('diagnostic'),
              onOpenOnboarding: () => context.pushNamed<bool>('onboarding'),
              onOpenFeedback: () => context.pushNamed('feedback'),
              onOpenSettings: () => context.pushNamed('settings'),
              onOpenBackup: () => context.pushNamed('backup'),
            );
          },
          routes: [
            GoRoute(
              path: '/learn',
              builder: (_, _) => const SizedBox.shrink(),
              routes: [practiceRoute(practiceNames[0])],
            ),
            GoRoute(
              path: '/patterns',
              redirect: (_, state) =>
                  store.catalog.shows(CatalogKey.patterns) ||
                      state.uri.path != '/patterns'
                  ? null
                  : store.catalog.shows(CatalogKey.courses)
                  ? '/essentials'
                  : '/learn',
              builder: (_, _) => const SizedBox.shrink(),
              routes: [practiceRoute(practiceNames[1])],
            ),
            GoRoute(
              path: '/essentials',
              redirect: (_, state) => _coursesRedirect(store, state.uri),
              builder: (_, _) => const SizedBox.shrink(),
              routes: [
                practiceRoute(practiceNames[2]),
                GoRoute(
                  path: 'lab',
                  name: 'shop-lab',
                  pageBuilder: (_, state) => _studyPage<void>(
                    state,
                    ShopLabScreen(
                      store: store,
                      onOpenLesson: (step) => _router!.pushNamed(
                        step.area == 'Database'
                            ? 'sql-lesson'
                            : 'engineering-lesson',
                        pathParameters: {
                          'lessonId': step.lessonId,
                          if (step.area != 'Database')
                            'courseId': step.area == 'Backend'
                                ? 'backend'
                                : 'frontend',
                        },
                      ),
                    ),
                  ),
                ),
                GoRoute(
                  path: 'course/:courseId',
                  name: 'essentials-course',
                  pageBuilder: (context, state) {
                    final course = essentialsCourses
                        .where(
                          (item) => item.id == state.pathParameters['courseId'],
                        )
                        .firstOrNull;
                    return _studyPage<void>(
                      state,
                      course == null
                          ? const _RouteNotFound()
                          : EssentialsCourseScreen(
                              course: course,
                              store: store,
                              onOpenLesson: (courseId, lessonId) =>
                                  context.pushNamed(
                                    courseId == 'sql'
                                        ? 'sql-lesson'
                                        : 'engineering-lesson',
                                    pathParameters: {
                                      'lessonId': lessonId,
                                      if (courseId != 'sql')
                                        'courseId': courseId,
                                    },
                                  ),
                            ),
                    );
                  },
                ),
                GoRoute(
                  path: 'sql/:lessonId',
                  name: 'sql-lesson',
                  pageBuilder: (_, state) {
                    final lesson = sqlLessons
                        .where(
                          (item) => item.id == state.pathParameters['lessonId'],
                        )
                        .firstOrNull;
                    return _studyPage<void>(
                      state,
                      lesson == null
                          ? const _RouteNotFound()
                          : SqlLessonScreen(
                              key: ValueKey(lesson.id),
                              lesson: lesson,
                              store: store,
                              onNext: (next) => _router!.pushNamed(
                                'sql-lesson',
                                pathParameters: {'lessonId': next.id},
                              ),
                            ),
                    );
                  },
                ),
                GoRoute(
                  path: 'engineering/:courseId/:lessonId',
                  name: 'engineering-lesson',
                  pageBuilder: (_, state) {
                    final courseId = state.pathParameters['courseId'];
                    final lessons = switch (courseId) {
                      'backend' => backendLessons,
                      'frontend' => frontendLessons,
                      _ => const <EngineeringLesson>[],
                    };
                    final lesson = lessons
                        .where(
                          (item) => item.id == state.pathParameters['lessonId'],
                        )
                        .firstOrNull;
                    return _studyPage<void>(
                      state,
                      lesson == null
                          ? const _RouteNotFound()
                          : EngineeringLessonScreen(
                              key: ValueKey(lesson.id),
                              lesson: lesson,
                              store: store,
                              onNext: (next) => _router!.pushNamed(
                                'engineering-lesson',
                                pathParameters: {
                                  'courseId': courseId!,
                                  'lessonId': next.id,
                                },
                              ),
                            ),
                    );
                  },
                ),
              ],
            ),
            GoRoute(
              path: '/roadmaps',
              builder: (_, _) => const SizedBox.shrink(),
              routes: [practiceRoute(practiceNames[3])],
            ),
            GoRoute(
              path: '/history',
              builder: (_, _) => const SizedBox.shrink(),
              routes: [practiceRoute(practiceNames[4])],
            ),
            GoRoute(
              path: '/admin',
              name: 'admin',
              redirect: (_, _) => _account == null ? '/settings' : null,
              pageBuilder: (_, state) =>
                  _studyPage<void>(state, AdminScreen(store: store)),
            ),
            GoRoute(
              path: '/diagnostic',
              name: 'diagnostic',
              redirect: (_, _) =>
                  store.catalog.shows(CatalogKey.check) ? null : '/learn',
              pageBuilder: (_, state) => _studyPage<Lesson>(
                state,
                InterviewDiagnosticScreen(store: store),
              ),
            ),
            GoRoute(
              path: '/settings',
              name: 'settings',
              pageBuilder: (context, state) => _studyPage<void>(
                state,
                SettingsScreen(
                  store: store,
                  onOpenBackup: () => context.pushNamed('backup'),
                  onOpenFeedback: () => context.pushNamed('feedback'),
                ),
              ),
            ),
            GoRoute(
              path: '/account',
              name: 'account',
              redirect: (_, _) => _account == null ? '/settings' : null,
              pageBuilder: (_, state) =>
                  _studyPage<void>(state, const AccountScreen()),
            ),
            GoRoute(
              path: '/onboarding',
              name: 'onboarding',
              pageBuilder: (_, state) =>
                  _studyPage<bool>(state, OnboardingScreen(store: store)),
            ),
            GoRoute(
              path: '/feedback',
              name: 'feedback',
              pageBuilder: (_, state) =>
                  _studyPage<void>(state, const FeedbackScreen()),
            ),
            GoRoute(
              path: '/backup',
              name: 'backup',
              pageBuilder: (_, state) =>
                  _studyPage<void>(state, BackupScreen(store: store)),
            ),
          ],
        ),
      ],
      errorBuilder: (_, _) => const _RouteNotFound(),
    );
    return _router!;
  }

  /// Sends links to hidden courses back to something visible.
  String? _coursesRedirect(PracticeStore store, Uri uri) {
    final catalog = store.catalog;
    final parts = uri.pathSegments;
    if (parts.contains('problem')) return null;
    final visible =
        catalog.shows(CatalogKey.courses) &&
        switch (parts) {
          [_, 'lab', ...] => catalog.showsCourse('lab'),
          [_, 'sql', ...] => catalog.showsCourse('sql'),
          [_, 'course' || 'engineering', final id, ...] => catalog.showsCourse(
            id,
          ),
          _ => true,
        };
    if (visible) return null;
    return catalog.shows(CatalogKey.patterns) ? '/patterns' : '/learn';
  }

  void _syncTheme() {
    final store = _observedStore;
    if (store == null) return;
    final next = _modeFor(store.preferences.appearance);
    if (next != _themeMode && mounted) setState(() => _themeMode = next);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final store = widget.store;
    if (store != null) _observeStore(store);
  }

  @override
  void didUpdateWidget(covariant ReasonmintApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.store, widget.store)) {
      final nextStore = widget.store;
      if (nextStore != null) {
        _observeStore(nextStore);
      } else {
        final previousStore = _observedStore;
        _account?.dispose();
        _account = null;
        _observedStore?.removeListener(_syncTheme);
        _observedStore = null;
        _router?.dispose();
        _router = null;
        _routerStore = null;
        previousStore?.dispose();
        setState(() => _themeMode = ThemeMode.system);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _account?.dispose();
    _observedStore?.removeListener(_syncTheme);
    _router?.dispose();
    _observedStore?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store ?? _observedStore;
    if (store == null) {
      return MaterialApp(
        title: 'Reasonmint',
        debugShowCheckedModeBanner: false,
        theme: studyTheme(Brightness.light),
        darkTheme: studyTheme(Brightness.dark),
        themeMode: _themeMode,
        home: WorkbookBootstrap(
          onStoreReady: _observeStore,
          builder: (_) => const SizedBox.shrink(),
        ),
      );
    }
    return MaterialApp.router(
      title: 'Reasonmint',
      debugShowCheckedModeBanner: false,
      theme: studyTheme(Brightness.light),
      darkTheme: studyTheme(Brightness.dark),
      themeMode: _themeMode,
      routerConfig: _routerFor(store),
      builder: (context, child) =>
          AccountScope(account: _account, child: child!),
    );
  }
}

class _RouteNotFound extends StatelessWidget {
  const _RouteNotFound();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off_outlined, size: 44),
            const SizedBox(height: 16),
            const Text('We could not find that Reasonmint page.'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.go('/learn'),
              child: const Text('Go to Learn'),
            ),
          ],
        ),
      ),
    ),
  );
}

class LearningHome extends StatefulWidget {
  const LearningHome({
    super.key,
    required this.store,
    this.closeStoreOnDispose = true,
    this.initialSelected = 0,
    this.onTabSelected,
    this.onOpenLesson,
    this.onOpenAttempt,
    this.onOpenEssentialsCourse,
    this.onOpenShopLab,
    this.onOpenEssentialsLesson,
    this.onOpenDiagnostic,
    this.onOpenOnboarding,
    this.onOpenFeedback,
    this.onOpenSettings,
    this.onOpenBackup,
    this.routeChild,
  });
  final PracticeStore store;
  final bool closeStoreOnDispose;
  final int initialSelected;
  final ValueChanged<int>? onTabSelected;
  final ValueChanged<Lesson>? onOpenLesson;
  final ValueChanged<SessionController>? onOpenAttempt;
  final ValueChanged<EssentialsCourse>? onOpenEssentialsCourse;
  final VoidCallback? onOpenShopLab;
  final OpenEssentialsLesson? onOpenEssentialsLesson;
  final Future<Lesson?> Function()? onOpenDiagnostic;
  final Future<bool?> Function()? onOpenOnboarding;
  final VoidCallback? onOpenFeedback;
  final VoidCallback? onOpenSettings, onOpenBackup;
  final Widget? routeChild;
  @override
  State<LearningHome> createState() => _LearningHomeState();
}

class _LearningHomeState extends State<LearningHome> {
  PracticeStore get store => widget.store;
  late final TextEditingController _historySearchController;
  int selected = 0;
  // Read live: setup, settings and sync can all change it.
  Catalog get catalog => store.catalog;
  PracticePath get _path => catalog.path(store.preferences.selectedTrack);
  int get track => _path.index;
  String blindQuery = '';
  String blindDifficulty = 'All';
  String curriculumProgressFilter = 'All progress';
  String historyQuery = '';
  String historyFilter = 'All attempts';
  bool savedOnly = false;
  bool codeReadyOnly = false;
  bool _filtersOpen = false;
  String masteryMilestone = 'All';

  @override
  void initState() {
    super.initState();
    _historySearchController = TextEditingController();
    selected = widget.initialSelected;
  }

  @override
  void didUpdateWidget(covariant LearningHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSelected != widget.initialSelected) {
      selected = widget.initialSelected;
    }
  }

  List<Lesson> get trackLessons => catalog.pathLessons(track);

  bool _hasCodeAndCases(Lesson lesson) =>
      sprintReferences.containsKey(lesson.id) &&
      codeSpecs.containsKey(lesson.id);

  void _clearHistorySearch() {
    _historySearchController.clear();
    setState(() => historyQuery = '');
  }

  void _resetHistoryFilters() {
    _historySearchController.clear();
    setState(() {
      historyQuery = '';
      historyFilter = 'All attempts';
    });
  }

  void _selectTrack(int value) {
    if (track == value) return;
    unawaited(_persistSelectedTrack(value));
  }

  Future<void> _persistSelectedTrack(int value) async {
    try {
      await store.updatePreferences(
        store.preferences.copyWith(selectedTrack: value),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'The selected roadmap could not be saved on this device.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDeleteAttempt(SessionController session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this attempt?'),
        content: Text(
          'This removes attempt ${session.attemptNumber} for '
          '${session.lesson.title}, including its saved reasoning, code drafts, '
          'and coach history. This cannot be undone. Other attempts and saved '
          'problems will stay in your workbook.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep attempt'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete attempt'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await store.deleteAttempt(session.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Attempt deleted from this device.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not delete the attempt. Your history is unchanged.',
          ),
        ),
      );
    }
  }

  int reviewedInTrack() => store.sessions
      .where(
        (s) =>
            s.stage == CoachingStage.complete &&
            trackLessons.any((l) => l.id == s.lesson.id),
      )
      .map((s) => s.lesson.id)
      .toSet()
      .length;
  String progressFor(Lesson lesson) {
    final attempts = store.sessions.where((s) => s.lesson.id == lesson.id);
    if (attempts.any((s) => s.stage != CoachingStage.complete)) {
      return 'Resume';
    }
    if (attempts.any((s) => s.stage == CoachingStage.complete)) {
      return 'Self-reviewed';
    }
    return attempts.isEmpty ? 'Start' : 'Resume';
  }

  String get _pathName => _path.name;

  Future<void> _choosePath() async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * .85,
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 4),
              child: Text(
                'Choose a path',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text(
                'Switch any time. Your progress carries over.',
                style: TextStyle(color: sheetContext.palette.muted),
              ),
            ),
            for (final PracticePath(:index, :name, :description)
                in catalog.paths)
              ListTile(
                key: Key('path-$index'),
                selected: index == track,
                selectedTileColor: sheetContext.palette.accentWash,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                title: Text(
                  name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(description),
                trailing: index == track
                    ? const Icon(Icons.check)
                    : Text('${catalog.pathLessons(index).length}'),
                onTap: () => Navigator.pop(sheetContext, index),
              ),
          ],
        ),
      ),
    );
    if (choice != null && mounted) _selectTrack(choice);
  }

  @override
  void dispose() {
    _historySearchController.dispose();
    if (widget.closeStoreOnDispose) store.dispose();
    super.dispose();
  }

  void openLesson(Lesson lesson) {
    final onOpenLesson = widget.onOpenLesson;
    if (onOpenLesson != null) {
      onOpenLesson(lesson);
      return;
    }
    final session = store.startOrResume(lesson);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(session: session, store: store),
      ),
    );
  }

  void openEssentialsCourse(EssentialsCourse course) {
    final onOpen = widget.onOpenEssentialsCourse;
    if (onOpen != null) {
      onOpen(course);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EssentialsCourseScreen(
          course: course,
          store: store,
          onOpenLesson: openEssentialsLesson,
        ),
      ),
    );
  }

  void openShopLab() {
    final onOpen = widget.onOpenShopLab;
    if (onOpen != null) {
      onOpen();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopLabScreen(
          store: store,
          onOpenLesson: (step) => openEssentialsLesson(
            step.area == 'Database' ? 'sql' : step.area.toLowerCase(),
            step.lessonId,
          ),
        ),
      ),
    );
  }

  void openEssentialsLesson(String courseId, String lessonId) {
    final onOpen = widget.onOpenEssentialsLesson;
    if (onOpen != null) {
      onOpen(courseId, lessonId);
      return;
    }
    final Widget? screen;
    if (courseId == 'sql') {
      final lesson = sqlLessons
          .where((item) => item.id == lessonId)
          .firstOrNull;
      screen = lesson == null
          ? null
          : SqlLessonScreen(
              key: ValueKey(lesson.id),
              lesson: lesson,
              store: store,
              onNext: (next) => openEssentialsLesson('sql', next.id),
            );
    } else {
      final lessons = courseId == 'backend' ? backendLessons : frontendLessons;
      final lesson = lessons.where((item) => item.id == lessonId).firstOrNull;
      screen = lesson == null
          ? null
          : EngineeringLessonScreen(
              key: ValueKey(lesson.id),
              lesson: lesson,
              store: store,
              onNext: (next) => openEssentialsLesson(courseId, next.id),
            );
    }
    if (screen == null) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen!));
  }

  Lesson? _practiceFor(PatternLesson pattern) => catalog
      .entries(
        mastery300Entries.where((entry) => entry.slug == pattern.problemSlug),
      )
      .firstOrNull
      ?.lesson;

  void _openPatternPractice(PatternLesson pattern) {
    if (_practiceFor(pattern) case final lesson?) openLesson(lesson);
  }

  void openAttempt(SessionController session) {
    final onOpenAttempt = widget.onOpenAttempt;
    if (onOpenAttempt != null) {
      onOpenAttempt(session);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(session: session, store: store),
      ),
    );
  }

  bool get _showsPatterns => catalog.shows(CatalogKey.patterns);
  bool get _showsCourses => catalog.shows(CatalogKey.courses);

  // Patterns (1) and Courses (2) keep their own URLs but share one destination.
  List<(IconData, IconData, String, int)> get _destinations => [
    (Icons.today_outlined, Icons.today, 'Today', 0),
    if (_showsPatterns || _showsCourses)
      (
        Icons.menu_book_outlined,
        Icons.menu_book,
        'Learn',
        _showsPatterns ? 1 : 2,
      ),
    (Icons.edit_outlined, Icons.edit, 'Practice', 3),
    (Icons.insights_outlined, Icons.insights, 'Progress', 4),
  ];

  int get _navIndex {
    final wanted = selected == 1 || selected == 2
        ? (_showsPatterns ? 1 : 2)
        : selected;
    return max(0, _destinations.indexWhere((item) => item.$4 == wanted));
  }

  void _selectDestination(int index) => _selectTab(_destinations[index].$4);

  void _selectTab(int value) {
    final onTabSelected = widget.onTabSelected;
    if (onTabSelected == null) {
      setState(() => selected = value);
    } else {
      onTabSelected(value);
    }
  }

  Future<void> _searchProblems() async {
    final lesson = await showSearch<Lesson?>(
      context: context,
      delegate: _ProblemSearchDelegate(store),
    );
    if (mounted && lesson != null) openLesson(lesson);
  }

  Future<void> _openStudyPlan() => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => ReadableSurface(
        scale: store.preferences.textScale,
        child: Scaffold(
          appBar: AppBar(title: const Text('Study plan')),
          body: ListenableBuilder(
            listenable: store,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
              children: [
                _studyPlanCard(),
                const SizedBox(height: 16),
                _dailyPracticeCard(),
                const SizedBox(height: 16),
                _weeklyPracticeCard(),
                const SizedBox(height: 16),
                if (catalog.shows(CatalogKey.check)) ...[
                  _diagnosticCard(),
                  const SizedBox(height: 16),
                ],
                _reviewPlan(),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> openDiagnostic() async {
    final onOpenDiagnostic = widget.onOpenDiagnostic;
    final lesson = onOpenDiagnostic == null
        ? await Navigator.of(context).push<Lesson>(
            MaterialPageRoute<Lesson>(
              builder: (_) => InterviewDiagnosticScreen(store: store),
            ),
          )
        : await onOpenDiagnostic();
    if (!mounted) return;
    if (lesson != null) openLesson(lesson);
  }

  Future<void> openOnboarding() async {
    final takeCheck = widget.onOpenOnboarding == null
        ? await Navigator.of(context).push<bool>(
            MaterialPageRoute<bool>(
              builder: (_) => OnboardingScreen(store: store),
            ),
          )
        : await widget.onOpenOnboarding!();
    if (mounted && takeCheck == true && catalog.shows(CatalogKey.check)) {
      await openDiagnostic();
    }
  }

  Future<void> toggleSaved(Lesson lesson) async {
    try {
      await store.toggleSaved(lesson);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save this change locally. Try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final routeChild = widget.routeChild;
    if (routeChild != null) return routeChild;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => ReadableSurface(
        scale: store.preferences.textScale,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 840;
            return Scaffold(
              appBar: AppBar(
                title: Row(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [ReasonmintWordmark()],
                      ),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    tooltip: 'Find a problem',
                    icon: const Icon(Icons.search),
                    onPressed: _searchProblems,
                  ),
                  IconButton(
                    tooltip: 'Profile & settings',
                    icon: const Icon(Icons.account_circle_outlined),
                    onPressed:
                        widget.onOpenSettings ??
                        () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SettingsScreen(store: store),
                          ),
                        ),
                  ),
                  if (wide)
                    Padding(
                      padding: const EdgeInsets.only(right: 24),
                      child: SaveStatus(store: store, compact: true),
                    ),
                ],
                bottom: const PreferredSize(
                  preferredSize: Size.fromHeight(1),
                  child: Divider(),
                ),
              ),
              body: Row(
                children: [
                  if (wide)
                    NavigationRail(
                      selectedIndex: _navIndex,
                      onDestinationSelected: _selectDestination,
                      labelType: NavigationRailLabelType.all,
                      destinations: [
                        for (final (icon, active, label, _) in _destinations)
                          NavigationRailDestination(
                            icon: Icon(icon),
                            selectedIcon: Icon(active),
                            label: Text(label),
                            padding: const EdgeInsets.symmetric(vertical: 4),
                          ),
                      ],
                    ),
                  if (wide) const VerticalDivider(width: 1),
                  Expanded(
                    // Fill the height so short pages start at the top.
                    child: SizedBox.expand(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          wide ? 48 : 24,
                          wide ? 42 : 30,
                          wide ? 48 : 24,
                          32,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: AnimatedSwitcher(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 180),
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  ),
                              child: KeyedSubtree(
                                key: ValueKey(selected),
                                child: switch (selected) {
                                  1 || 2 when _showsPatterns || _showsCourses =>
                                    _learnTab(),
                                  3 => _practice(),
                                  4 => _progress(),
                                  _ => _today(wide),
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: wide
                  ? null
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: context.palette.line),
                        ),
                      ),
                      child: NavigationBar(
                        selectedIndex: _navIndex,
                        onDestinationSelected: _selectDestination,
                        destinations: [
                          for (final (icon, active, label, _) in _destinations)
                            NavigationDestination(
                              icon: Icon(icon),
                              selectedIcon: Icon(active),
                              label: label,
                            ),
                        ],
                      ),
                    ),
            );
          },
        ),
      ),
    );
  }

  Widget _pageTitle(String title, [String? subtitle]) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 30,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -.7,
          ),
        ),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(fontSize: 16, color: context.palette.muted),
        ),
      ],
    ],
  );

  Widget _learnTab() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _pageTitle('Learn', 'Short lessons you can use in the next problem.'),
      const SizedBox(height: 18),
      if (_showsPatterns && _showsCourses) ...[
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 1, label: Text('Patterns')),
            ButtonSegment(value: 2, label: Text('Courses')),
          ],
          selected: {selected},
          onSelectionChanged: (value) => _selectTab(value.first),
        ),
        const SizedBox(height: 22),
      ],
      if (_showsPatterns && (selected == 1 || !_showsCourses))
        PatternLibrary(
          onPractice: _openPatternPractice,
          canPractice: (pattern) => _practiceFor(pattern) != null,
          isShown: (pattern) =>
              catalog.shows(CatalogKey.pattern(pattern.title)),
        )
      else if (_showsCourses)
        SoftwareEssentials(
          store: store,
          onOpenCourse: openEssentialsCourse,
          onOpenLesson: openEssentialsLesson,
          onOpenLab: openShopLab,
        ),
    ],
  );

  Widget _today(bool wide) {
    final reviewedIds = {
      for (final session in store.sessions)
        if (session.stage == CoachingStage.complete) session.lesson.id,
    };
    final active = store.latestIncomplete;
    final dueReviews = store.dueReviewsAt(DateTime.now());
    final due = active == null ? dueReviews.firstOrNull : null;
    final pathDone = trackLessons.every(
      (lesson) => reviewedIds.contains(lesson.id),
    );
    final lesson =
        active?.lesson ??
        due?.lesson ??
        trackLessons
            .where((lesson) => !reviewedIds.contains(lesson.id))
            .firstOrNull ??
        trackLessons.first;
    final (label, detail, action) = active != null
        ? (
            'Pick up where you left off',
            'You are on the ${active.stage.label.toLowerCase()} step.',
            'Continue',
          )
        : due != null
        ? (
            'Time to revisit',
            'Try it from memory first. This keeps the idea fresh.',
            'Review now',
          )
        : pathDone
        ? (
            'You finished $_pathName',
            'Try one again from memory, or choose another path.',
            'Practice again',
          )
        : (
            'Your next problem',
            'Understand it, plan it, then code it. One step at a time.',
            'Start',
          );
    final name = store.preferences.displayName.trim();
    final suggestion = recommendPath(store.preferences);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pageTitle(name.isEmpty ? 'Today' : 'Hi, $name'),
        if (store.saveFailed || store.preferencesSaveFailed) ...[
          const SizedBox(height: 10),
          SaveStatus(store: store),
        ],
        if (catalog.announcement.trim().isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            key: const Key('announcement'),
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.palette.accentWash,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.campaign_outlined, color: context.palette.accent),
                const SizedBox(width: 12),
                Expanded(child: Text(catalog.announcement.trim())),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(wide ? 28 : 22),
          decoration: BoxDecoration(
            color: context.palette.sheet,
            border: Border.all(color: context.palette.line),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: noteLabel.copyWith(color: context.palette.accent),
              ),
              const SizedBox(height: 10),
              Text(
                lesson.title,
                style: const TextStyle(
                  fontSize: 26,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                lesson.pattern,
                style: TextStyle(fontSize: 15, color: context.palette.muted),
              ),
              const SizedBox(height: 14),
              Text(detail, style: const TextStyle(fontSize: 16, height: 1.5)),
              const SizedBox(height: 20),
              SizedBox(
                width: wide ? null : double.infinity,
                child: FilledButton(
                  key: const Key('start-next'),
                  onPressed: () => openLesson(lesson),
                  child: Text(action),
                ),
              ),
            ],
          ),
        ),
        if (active != null && dueReviews.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(Icons.replay, color: context.palette.accent),
              title: Text(
                dueReviews.length == 1
                    ? '1 problem to revisit'
                    : '${dueReviews.length} problems to revisit',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _selectTab(4),
            ),
          ),
        ],
        if (!store.preferences.onboardingSeen) ...[
          const SizedBox(height: 12),
          _startingPointCard(),
        ] else if (store.preferences.diagnosticCompletedAt != null &&
            suggestion != null &&
            catalog.paths.any((path) => path.index == suggestion.trackIndex) &&
            suggestion.trackIndex != track) ...[
          const SizedBox(height: 12),
          _recommendationCard(suggestion),
        ],
        const SizedBox(height: 12),
        _weekCard(),
      ],
    );
  }

  Set<int> _practiceDaysThisWeek() {
    final now = DateTime.now();
    final weekStart = DateTime.utc(
      now.year,
      now.month,
      now.day - now.weekday + 1,
    );
    final weekEnd = weekStart.add(const Duration(days: 7));
    final days = <int>{};
    for (final session in store.sessions) {
      for (final date in [session.startedAt, ?session.completedAt]) {
        final local = date.toLocal();
        final day = DateTime.utc(local.year, local.month, local.day);
        if (!day.isBefore(weekStart) && day.isBefore(weekEnd)) {
          days.add(day.weekday);
        }
      }
    }
    return days;
  }

  Widget _weekCard() {
    final days = _practiceDaysThisWeek();
    final goal = store.preferences.weeklyGoalDays;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('open-study-plan'),
        onTap: _openStudyPlan,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('This week', style: noteLabel)),
                  Text(
                    '${days.length} of $goal days',
                    style: TextStyle(
                      fontSize: 14,
                      color: context.palette.muted,
                    ),
                  ),
                  Icon(Icons.chevron_right, color: context.palette.muted),
                ],
              ),
              const SizedBox(height: 14),
              _weekDots(days),
            ],
          ),
        ),
      ),
    );
  }

  Widget _weekDots(Set<int> practiceDays) {
    const short = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const full = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final today = DateTime.now().weekday;
    return Row(
      children: List.generate(7, (index) {
        final practiced = practiceDays.contains(index + 1);
        final isToday = today == index + 1;
        return Expanded(
          child: Semantics(
            label:
                '${full[index]}, ${practiced ? 'practiced' : 'no practice yet'}${isToday ? ', today' : ''}',
            child: ExcludeSemantics(
              child: Column(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: practiced
                          ? context.palette.accent
                          : context.palette.recess,
                      border: isToday && !practiced
                          ? Border.all(color: context.palette.accent, width: 2)
                          : null,
                    ),
                    child: practiced
                        ? Icon(
                            Icons.check,
                            size: 16,
                            color: context.palette.onAccent,
                          )
                        : null,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    short[index],
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 12,
                      color: isToday
                          ? context.palette.ink
                          : context.palette.muted,
                      fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _studyPlanCard() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: context.palette.recess,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Your study plan', style: noteLabel),
        const SizedBox(height: 8),
        Text(
          '${store.preferences.dailyGoalMinutes} minutes a day · ${store.preferences.weeklyGoalDays} days a week',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        if (store.preferences.targetRole.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Preparing for ${store.preferences.targetRole.trim()}',
            style: TextStyle(fontSize: 14, color: context.palette.muted),
          ),
        ],
        if (store.preferences.targetInterviewDate case final date?) ...[
          const SizedBox(height: 4),
          Text(
            'Target date · ${MaterialLocalizations.of(context).formatMediumDate(date)}',
            style: TextStyle(fontSize: 14, color: context.palette.muted),
          ),
        ],
      ],
    ),
  );

  Widget _dailyPracticeCard() {
    final steps = dailyPracticePlan(
      preferences: store.preferences,
      trackLessons: trackLessons,
      sessions: store.sessions,
      reviewSchedule: store.reviewSchedule,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.palette.sheet,
        border: Border.all(color: context.palette.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Today’s practice', style: noteLabel),
          const SizedBox(height: 8),
          Text(
            steps.isEmpty
                ? 'You’re caught up in this path.'
                : '${steps.length} suggested ${steps.length == 1 ? 'session' : 'sessions'} for your ${store.preferences.dailyGoalMinutes}-minute goal',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'A starting point, not a timer. Work at your own pace.',
            style: TextStyle(fontSize: 14, color: context.palette.muted),
          ),
          if (steps.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final (index, step) in steps.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: context.palette.recess,
                  foregroundColor: context.palette.ink,
                  child: Text('${index + 1}'),
                ),
                title: Text(step.lesson.title),
                subtitle: Text(step.reason),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () => openLesson(step.lesson),
              ),
          ],
        ],
      ),
    );
  }

  Widget _startingPointCard() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: context.palette.accentWash,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'New here?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text('Answer two quick questions and we’ll pick your path.'),
        const SizedBox(height: 6),
        TextButton(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: openOnboarding,
          child: const Text('Find my path'),
        ),
      ],
    ),
  );

  Widget _recommendationCard(PathRecommendation suggestion) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: context.palette.sheet,
      border: Border.all(color: context.palette.line),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Suggested for you', style: noteLabel),
        const SizedBox(height: 8),
        Text(
          suggestion.title,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          suggestion.reason,
          style: TextStyle(
            fontSize: 15,
            height: 1.5,
            color: context.palette.muted,
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _selectTrack(suggestion.trackIndex),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Switch to this path'),
        ),
      ],
    ),
  );

  Widget _diagnosticCard() {
    final completedAt = store.preferences.diagnosticCompletedAt;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.palette.sheet,
        border: Border.all(color: context.palette.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 560;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('A quick starting point', style: noteLabel),
              const SizedBox(height: 8),
              Text(
                completedAt == null
                    ? 'Choose what to practice next.'
                    : 'Your next patterns are ready.',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                completedAt == null
                    ? 'Answer eight short interview scenarios. Get a focused path from your results.'
                    : 'Retake the short check anytime to refresh your suggested path on Home.',
                style: TextStyle(color: context.palette.muted, height: 1.5),
              ),
              if (completedAt != null) ...[
                const SizedBox(height: 7),
                Text(
                  'Last completed ${MaterialLocalizations.of(context).formatMediumDate(completedAt.toLocal())}',
                  style: TextStyle(fontSize: 13, color: context.palette.muted),
                ),
              ],
            ],
          );
          final action = FilledButton.icon(
            onPressed: openDiagnostic,
            icon: const Icon(Icons.route_outlined),
            label: Text(
              completedAt == null ? 'Start diagnostic' : 'View or retake',
            ),
          );
          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [copy, const SizedBox(height: 16), action],
            );
          }
          return Row(
            children: [
              Expanded(child: copy),
              const SizedBox(width: 16),
              action,
            ],
          );
        },
      ),
    );
  }

  Widget _weeklyPracticeCard() {
    final days = _practiceDaysThisWeek();
    final left = store.preferences.weeklyGoalDays - days.length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.palette.sheet,
        border: Border.all(color: context.palette.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('This week', style: noteLabel),
          const SizedBox(height: 8),
          Text(
            left <= 0
                ? 'You reached your weekly goal.'
                : '$left more ${left == 1 ? 'day' : 'days'} to reach your goal.',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
          _weekDots(days),
        ],
      ),
    );
  }

  Widget _lessonTile(Lesson lesson, int number, {String? title, String? tag}) {
    final status = progressFor(lesson);
    final done = status == 'Self-reviewed';
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 8),
      onTap: () => openLesson(lesson),
      leading: SizedBox(
        width: 28,
        child: Center(
          child: done
              ? Icon(
                  Icons.check_circle,
                  size: 22,
                  color: context.palette.accent,
                  semanticLabel: 'Reviewed',
                )
              : Text(
                  '$number',
                  style: TextStyle(fontSize: 14, color: context.palette.muted),
                ),
        ),
      ),
      title: Text(
        title ?? lesson.title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      subtitle: Text.rich(
        TextSpan(
          children: [
            if (status == 'Resume')
              TextSpan(
                text: 'In progress · ',
                style: TextStyle(color: context.palette.accent),
              ),
            TextSpan(text: tag ?? lesson.pattern),
            if (_hasCodeAndCases(lesson)) const TextSpan(text: ' · Test cases'),
          ],
        ),
        style: TextStyle(fontSize: 14, color: context.palette.muted),
      ),
      trailing: IconButton(
        tooltip: store.isSaved(lesson)
            ? 'Remove saved problem'
            : 'Save problem',
        icon: Icon(
          store.isSaved(lesson) ? Icons.bookmark : Icons.bookmark_border,
        ),
        onPressed: () => toggleSaved(lesson),
      ),
    );
  }

  Widget _reviewPlan({bool showAll = false}) {
    final now = DateTime.now();
    final schedule = store.reviewSchedule;
    final due = schedule
        .where((assignment) => assignment.isDueAt(now))
        .toList();
    final candidates = showAll || due.isEmpty ? schedule : due;
    final visible = showAll ? candidates : candidates.take(4).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.palette.sheet,
        border: Border.all(color: context.palette.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Reviews', style: noteLabel)),
              Text(
                due.isEmpty
                    ? '${schedule.length} scheduled'
                    : '${due.length} due',
                style: TextStyle(fontSize: 13, color: context.palette.muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            due.isEmpty ? 'Nothing due today.' : 'Time to revisit.',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 5),
          Text(
            'Finished problems come back after 1, 3, 7, then 14 days, sooner if you found one hard.',
            style: TextStyle(
              fontSize: 13,
              height: 1.55,
              color: context.palette.muted,
            ),
          ),
          if (visible.isEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Finish a problem and it will show up here.',
              style: TextStyle(fontSize: 14),
            ),
          ] else ...[
            const SizedBox(height: 10),
            for (final assignment in visible)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(assignment.lesson.title),
                subtitle: Text(
                  assignment.isDueAt(now)
                      ? 'Due now · ${assignment.intervalDays}-day interval'
                      : 'Due ${MaterialLocalizations.of(context).formatMediumDate(assignment.dueAt.toLocal())}',
                ),
                trailing: TextButton(
                  onPressed: () => openLesson(assignment.lesson),
                  child: Text(assignment.isDueAt(now) ? 'Review' : 'Preview'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _curriculumPath(List<Blind75Entry> source) {
    final entries = catalog.entries(source);
    final whole = identical(source, mastery300Entries);
    final normalizedQuery = blindQuery.trim().toLowerCase();
    final milestoneLimit = switch (masteryMilestone) {
      'Core 75' => 75,
      'Core 150' => 150,
      'Breadth 250' => 250,
      'Mastery 300' => 300,
      _ => null,
    };
    final milestoneEntries = entries.where((entry) {
      return !whole || milestoneLimit == null || entry.number <= milestoneLimit;
    }).toList();
    final completedIds = store.sessions
        .where((session) => session.stage == CoachingStage.complete)
        .map((session) => session.lesson.id)
        .toSet();
    final activeIds = store.sessions
        .where((session) => session.stage != CoachingStage.complete)
        .map((session) => session.lesson.id)
        .toSet();
    String statusFor(Blind75Entry entry) {
      if (activeIds.contains(entry.lesson.id)) return 'In progress';
      if (completedIds.contains(entry.lesson.id)) return 'Self-reviewed';
      return 'Not started';
    }

    final activeFilters = [
      blindDifficulty != 'All',
      curriculumProgressFilter != 'All progress',
      savedOnly,
      codeReadyOnly,
      whole && masteryMilestone != 'All',
    ].where((on) => on).length;
    final visibleEntries = milestoneEntries.where((entry) {
      final matchesQuery =
          normalizedQuery.isEmpty ||
          entry.title.toLowerCase().contains(normalizedQuery) ||
          entry.pattern.toLowerCase().contains(normalizedQuery) ||
          entry.lesson.summary.toLowerCase().contains(normalizedQuery);
      final matchesDifficulty =
          blindDifficulty == 'All' || entry.difficulty == blindDifficulty;
      final status = statusFor(entry);
      final matchesProgress = switch (curriculumProgressFilter) {
        'Not self-reviewed' => status != 'Self-reviewed',
        'Self-reviewed' => status == 'Self-reviewed',
        _ => true,
      };
      return matchesQuery &&
          matchesDifficulty &&
          matchesProgress &&
          (!savedOnly || store.isSaved(entry.lesson)) &&
          (!codeReadyOnly || _hasCodeAndCases(entry.lesson));
    }).toList();
    final phases = <String, List<Blind75Entry>>{};
    for (final entry in visibleEntries) {
      phases.putIfAbsent(entry.phase, () => []).add(entry);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          onChanged: (value) => setState(() => blindQuery = value),
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            labelText: 'Find a problem or pattern',
            prefixIcon: Icon(Icons.search),
            hintText: 'Try “trees” or “Two Sum”',
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                '${visibleEntries.length} of ${milestoneEntries.length} problems',
                style: TextStyle(fontSize: 14, color: context.palette.muted),
              ),
            ),
            TextButton.icon(
              key: const Key('toggle-filters'),
              onPressed: () => setState(() => _filtersOpen = !_filtersOpen),
              icon: Icon(_filtersOpen ? Icons.expand_less : Icons.tune),
              label: Text(
                activeFilters == 0 ? 'Filter' : 'Filter · $activeFilters',
              ),
            ),
          ],
        ),
        if (_filtersOpen) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final level in ['Easy', 'Medium', 'Hard'])
                FilterChip(
                  label: Text(level),
                  selected: blindDifficulty == level,
                  onSelected: (on) =>
                      setState(() => blindDifficulty = on ? level : 'All'),
                ),
              FilterChip(
                label: const Text('Not done'),
                selected: curriculumProgressFilter == 'Not self-reviewed',
                onSelected: (on) => setState(
                  () => curriculumProgressFilter = on
                      ? 'Not self-reviewed'
                      : 'All progress',
                ),
              ),
              FilterChip(
                label: const Text('Saved'),
                selected: savedOnly,
                onSelected: (value) => setState(() => savedOnly = value),
              ),
              FilterChip(
                key: const Key('code-ready-filter'),
                label: const Text('Has test cases'),
                selected: codeReadyOnly,
                onSelected: (value) => setState(() => codeReadyOnly = value),
              ),
              if (whole)
                for (final milestone in ['Core 75', 'Core 150', 'Breadth 250'])
                  FilterChip(
                    label: Text(milestone),
                    selected: masteryMilestone == milestone,
                    onSelected: (on) => setState(
                      () => masteryMilestone = on ? milestone : 'All',
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (visibleEntries.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Text('No problems match those filters.'),
          ),
        if (normalizedQuery.isNotEmpty)
          ...visibleEntries.map(
            (entry) => _lessonTile(
              entry.lesson,
              entry.number,
              title: entry.title,
              tag: entry.difficulty,
            ),
          )
        else
          ...phases.entries.map((phase) {
            final patterns = <String, List<Blind75Entry>>{};
            for (final entry in phase.value) {
              patterns.putIfAbsent(entry.pattern, () => []).add(entry);
            }
            return ExpansionTile(
              key: PageStorageKey<String>('blind-phase-${phase.key}'),
              tilePadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(
                phase.key,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                '${phase.value.length} problems',
                style: const TextStyle(fontSize: 14),
              ),
              initiallyExpanded:
                  normalizedQuery.isNotEmpty ||
                  phase.key == entries.first.phase,
              children: patterns.entries.map((pattern) {
                final patternEntries = milestoneEntries
                    .where(
                      (entry) =>
                          entry.phase == phase.key &&
                          entry.pattern == pattern.key,
                    )
                    .toList();
                final patternReviewed = patternEntries
                    .where((entry) => statusFor(entry) == 'Self-reviewed')
                    .map((entry) => entry.lesson.id)
                    .toSet()
                    .length;
                final nextPatternEntry =
                    pattern.value
                        .where((entry) => statusFor(entry) == 'In progress')
                        .firstOrNull ??
                    pattern.value
                        .where((entry) => statusFor(entry) != 'Self-reviewed')
                        .firstOrNull;
                return ExpansionTile(
                  key: PageStorageKey<String>(
                    'blind-pattern-${phase.key}-${pattern.key}',
                  ),
                  tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                  title: Text(
                    pattern.key,
                    style: const TextStyle(fontSize: 16),
                  ),
                  subtitle: Text(
                    '$patternReviewed of ${patternEntries.length} done',
                    style: const TextStyle(fontSize: 14),
                  ),
                  initiallyExpanded: normalizedQuery.isNotEmpty,
                  children: [
                    if (nextPatternEntry != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                          child: TextButton.icon(
                            onPressed: () =>
                                openLesson(nextPatternEntry.lesson),
                            icon: const Icon(Icons.arrow_forward, size: 17),
                            label: Text(
                              statusFor(nextPatternEntry) == 'In progress'
                                  ? 'Resume this pattern'
                                  : 'Start this pattern',
                            ),
                          ),
                        ),
                      ),
                    ...pattern.value.map(
                      (entry) => _lessonTile(
                        entry.lesson,
                        entry.number,
                        title: entry.title,
                        tag: entry.difficulty,
                      ),
                    ),
                  ],
                );
              }).toList(),
            );
          }),
        const SizedBox(height: 10),
      ],
    );
  }

  List<Blind75Entry> _entriesFor(InterviewSprintDay day) => catalog.entries([
    for (final slug in day.slugs)
      mastery300Entries.firstWhere((entry) => entry.slug == slug),
  ]);

  Widget _interviewSprintPath(InterviewSprint sprint) {
    final completedIds = store.sessions
        .where((session) => session.stage == CoachingStage.complete)
        .map((session) => session.lesson.id)
        .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (dayIndex, day) in sprint.days.indexed)
          Builder(
            builder: (context) {
              final entries = _entriesFor(day);
              if (entries.isEmpty) return const SizedBox.shrink();
              final startNumber = sprint.days
                  .take(dayIndex)
                  .fold<int>(
                    0,
                    (count, previous) => count + _entriesFor(previous).length,
                  );
              final reviewed = entries
                  .where((entry) => completedIds.contains(entry.lesson.id))
                  .length;
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  key: PageStorageKey<String>(
                    'sprint-${sprint.title}-${day.title}',
                  ),
                  initiallyExpanded:
                      sprint == lastDayInterviewSprint || startNumber == 0,
                  title: Text(
                    day.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '$reviewed of ${entries.length} done · ${day.focus}',
                    style: const TextStyle(fontSize: 14, height: 1.4),
                  ),
                  children: [
                    for (final (index, entry) in entries.indexed)
                      _lessonTile(
                        entry.lesson,
                        startNumber + index + 1,
                        title: entry.title,
                        tag: entry.difficulty,
                      ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _practice() {
    final reviewed = reviewedInTrack();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pageTitle('Practice'),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: context.palette.sheet,
            border: Border.all(color: context.palette.line),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text(
                    _pathName,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextButton.icon(
                    key: const Key('change-path'),
                    onPressed: _choosePath,
                    icon: const Icon(Icons.swap_horiz, size: 20),
                    label: const Text('Change path'),
                  ),
                ],
              ),
              Text(
                _path.description,
                style: TextStyle(color: context.palette.muted),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: reviewed / trackLessons.length,
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$reviewed of ${trackLessons.length} done',
                style: TextStyle(fontSize: 14, color: context.palette.muted),
              ),
            ],
          ),
        ),
        if (track != PracticePath.added &&
            catalog.paths.any((path) => path.index == PracticePath.added)) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            key: const Key('see-added'),
            onPressed: () => _selectTrack(PracticePath.added),
            icon: const Icon(Icons.auto_awesome_outlined, size: 20),
            label: Text(switch (catalog.addedEntries.length) {
              1 => 'See 1 new problem',
              final count => 'See $count new problems',
            }),
          ),
        ],
        const SizedBox(height: 18),
        if (track == 3 || track == 4)
          _curriculumPath(track == 3 ? blind75Entries : mastery300Entries)
        else if (PracticePath.sprint(track) case final sprint?)
          _interviewSprintPath(sprint)
        else
          for (final (index, lesson) in trackLessons.indexed)
            _lessonTile(lesson, index + 1),
        if (track >= 3 && track != PracticePath.added) ...[
          const SizedBox(height: 16),
          Text(
            'Hints and explanations are written by Reasonmint. Full problem statements open on LeetCode, which is not affiliated with us.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: context.palette.muted,
            ),
          ),
          if (_pathSource case final source?)
            TextButton.icon(
              onPressed: () =>
                  launchUrl(source, mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Where this list comes from'),
            ),
        ],
      ],
    );
  }

  Uri? get _pathSource => switch (track) {
    3 => Uri.https('blind-75.com', '/'),
    5 || 6 => Uri.https('www.techinterviewhandbook.org', '/grind75/'),
    7 => Uri.https(
      'www.techinterviewhandbook.org',
      '/coding-interview-study-plan/',
    ),
    _ => null,
  };

  Widget _progress() {
    final allSessions = store.sessions;
    final query = historyQuery.trim().toLowerCase();
    final visibleSessions = allSessions.where((session) {
      final matchesStatus = switch (historyFilter) {
        'In progress' => session.stage != CoachingStage.complete,
        'Finished' => session.stage == CoachingStage.complete,
        _ => true,
      };
      final searchText =
          '${session.lesson.title} ${session.lesson.pattern} '
                  '${session.lesson.id} ${session.language.label} '
                  '${session.stage.label} ${session.attemptNumber} '
                  '${session.takeaway} ${session.reflection}'
              .toLowerCase();
      return matchesStatus && (query.isEmpty || searchText.contains(query));
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pageTitle(
          'Progress',
          store.selfReviewed == 1
              ? '1 problem finished'
              : '${store.selfReviewed} problems finished',
        ),
        const SizedBox(height: 18),
        if (allSessions.isEmpty)
          _firstAttemptCard()
        else ...[
          _reviewPlan(showAll: true),
          const SizedBox(height: 12),
          _insightJournal(visibleSessions, searchActive: query.isNotEmpty),
        ],
        const SizedBox(height: 12),
        _savedProblems(),
        if (allSessions.isNotEmpty) ...[
          const SizedBox(height: 28),
          const Text(
            'Attempts',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _historySearchController,
            onChanged: (value) => setState(() => historyQuery = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: 'Find an attempt',
              hintText: 'Problem, pattern, language, or insight',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: historyQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: _clearHistorySearch,
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['All attempts', 'In progress', 'Finished']
                .map(
                  (filter) => ChoiceChip(
                    label: Text(filter),
                    selected: historyFilter == filter,
                    onSelected: (_) => setState(() => historyFilter = filter),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          Text(
            '${visibleSessions.length} of ${allSessions.length} attempts',
            style: TextStyle(fontSize: 14, color: context.palette.muted),
          ),
        ],
        if (store.unavailableAttempts > 0)
          Text(
            '${store.unavailableAttempts} older attempts could not be opened. Their saved records have been kept.',
            style: const TextStyle(fontSize: 12, height: 1.6),
          ),
        if (allSessions.isNotEmpty && visibleSessions.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No attempts match this search and filter.',
                  style: TextStyle(color: context.palette.muted),
                ),
                TextButton(
                  onPressed: _resetHistoryFilters,
                  child: const Text('Clear search and filters'),
                ),
              ],
            ),
          ),
        ...visibleSessions.map(
          (session) => Column(
            children: [
              const Divider(),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
                title: Text(
                  session.lesson.title,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                subtitle: Text(
                  'Attempt ${session.attemptNumber} · ${session.stage.label}\n${session.language.label} · ${session.hintsUsed} hints${session.solutionRevealed ? ' · solution viewed' : ''}',
                ),
                isThreeLine: true,
                trailing: IconButton(
                  tooltip: 'Delete attempt',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _confirmDeleteAttempt(session),
                ),
                onTap: () => openAttempt(session),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _firstAttemptCard() => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Nothing here yet',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'Your attempts, notes and reviews will appear here after your first problem.',
            style: TextStyle(color: context.palette.muted),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => openLesson(trackLessons.first),
            child: const Text('Start a problem'),
          ),
        ],
      ),
    ),
  );

  Widget _insightJournal(
    List<SessionController> visibleSessions, {
    required bool searchActive,
  }) {
    final seen = <String>{};
    final entries = visibleSessions.where((session) {
      return session.stage == CoachingStage.complete &&
          (session.takeaway.isNotEmpty || session.reflection.isNotEmpty) &&
          seen.add(session.lesson.id);
    }).toList();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const Icon(Icons.lightbulb_outline),
        title: const Text('Your takeaways'),
        subtitle: Text('${entries.length} problems with a reflection'),
        children: entries.isEmpty
            ? const [
                Padding(
                  padding: EdgeInsets.all(18),
                  child: Text('Finish a problem to save your first takeaway.'),
                ),
              ]
            : [
                for (final session in entries.take(8))
                  ListTile(
                    title: Text(session.lesson.title),
                    subtitle: Text(
                      session.takeaway.isNotEmpty
                          ? session.takeaway
                          : session.reflection,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.north_east, size: 17),
                    onTap: () => _openInsight(session),
                  ),
                if (entries.length > 8)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      searchActive
                          ? 'Refine your search to find another insight.'
                          : 'Showing the latest 8. Search above for older insights.',
                      style: TextStyle(color: context.palette.muted),
                    ),
                  ),
              ],
      ),
    );
  }

  Future<void> _openInsight(SessionController session) async {
    final edit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(session.lesson.title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(session.lesson.pattern, style: noteLabel),
              if (session.takeaway.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('Your takeaway', style: noteLabel),
                const SizedBox(height: 6),
                SelectableText(session.takeaway),
              ],
              if (session.reflection.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('Your reflection', style: noteLabel),
                const SizedBox(height: 6),
                SelectableText(session.reflection),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Edit takeaway'),
          ),
        ],
      ),
    );
    if (edit == true && mounted) {
      await editTakeaway(context, session, store);
    }
  }

  Widget _savedProblems() {
    final lessons = catalog.visibleLessons.where(store.isSaved).toList();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const Icon(Icons.bookmark_border),
        title: const Text('Saved problems'),
        subtitle: Text('${lessons.length} saved'),
        children: lessons.isEmpty
            ? const [
                Padding(
                  padding: EdgeInsets.all(18),
                  child: Text(
                    'Tap the bookmark on any problem to keep it here.',
                  ),
                ),
              ]
            : lessons
                  .map(
                    (lesson) => ListTile(
                      title: Text(lesson.title),
                      subtitle: Text(lesson.pattern),
                      trailing: const Icon(Icons.north_east, size: 17),
                      onTap: () => openLesson(lesson),
                    ),
                  )
                  .toList(),
      ),
    );
  }
}

class _ProblemSearchDelegate extends SearchDelegate<Lesson?> {
  _ProblemSearchDelegate(this.store)
    : super(searchFieldLabel: 'Find a problem');

  final PracticeStore store;

  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(
        tooltip: 'Clear search',
        onPressed: () => query = '',
        icon: const Icon(Icons.close),
      ),
  ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
    tooltip: 'Close search',
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back),
  );

  @override
  Widget buildResults(BuildContext context) => _results(context);

  @override
  Widget buildSuggestions(BuildContext context) => _results(context);

  Widget _results(BuildContext context) {
    final term = query.trim().toLowerCase();
    final lessons = term.isEmpty
        ? (store.catalog.pathLessons(5).isEmpty
                  ? store.catalog.visibleLessons
                  : store.catalog.pathLessons(5))
              .take(8)
              .toList()
        : store.catalog.visibleLessons
              .where((lesson) {
                final searchable = '${lesson.title} ${lesson.pattern}'
                    .toLowerCase();
                return searchable.contains(term);
              })
              .take(60)
              .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
          child: Text(
            term.isEmpty
                ? 'Popular problems'
                : '${lessons.length}${lessons.length == 60 ? '+' : ''} matches',
            style: noteLabel,
          ),
        ),
        if (lessons.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No matching problems. Try a title or pattern.'),
          ),
        for (final lesson in lessons)
          Card(
            child: ListTile(
              title: Text(lesson.title),
              subtitle: Text(lesson.pattern),
              trailing: Icon(
                store.sessions.any((session) => session.lesson.id == lesson.id)
                    ? Icons.history
                    : Icons.north_east,
                size: 19,
              ),
              onTap: () => close(context, lesson),
            ),
          ),
      ],
    );
  }
}
