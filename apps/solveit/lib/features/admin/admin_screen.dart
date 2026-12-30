import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../data/catalog.dart';
import '../../data/practice_paths.dart';
import '../../ui/app_theme.dart';
import '../account/account_controller.dart';
import '../account/account_screen.dart';
import '../catalog/catalog_controller.dart';
import '../catalog/catalog_service.dart';
import '../coaching/practice_screen.dart';
import '../coaching/session_controller.dart';
import '../essentials/essentials_catalog.dart';
import '../patterns/pattern_library.dart';
import 'admin_controller.dart';
import 'problem_editor.dart';

/// Lets an admin in and explains to anyone else what is missing. The server
/// checks every request again, so opening this page gives nobody any access.
class AdminScreen extends StatelessWidget {
  const AdminScreen({
    super.key,
    required this.store,
    this.service = const FirestoreCatalog(),
  });
  final PracticeStore store;
  final CatalogAdmin service;

  @override
  Widget build(BuildContext context) {
    final account = AccountScope.of(context);
    final user = account?.user;
    if (account != null && user != null && account.isAdmin) {
      return AdminPanel(
        key: ValueKey(user.id),
        store: store,
        service: service,
        userId: user.id,
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Admin'), leading: _back(context)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: account == null
                ? const [Text('Accounts are turned off in this version.')]
                : user == null
                ? [
                    const Text('Sign in with your admin account.'),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AccountScreen(),
                        ),
                      ),
                      child: const Text('Sign in'),
                    ),
                  ]
                : switch (account.adminAccess) {
                    AdminAccess.checking => const [
                      Center(child: CircularProgressIndicator()),
                    ],
                    AdminAccess.failed => [
                      const Text(
                        'We couldn’t check your access. Check your connection.',
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: account.refreshAdmin,
                        child: const Text('Try again'),
                      ),
                    ],
                    _ => _notAdmin(context, account, user.id),
                  },
          ),
        ),
      ),
    );
  }

  List<Widget> _notAdmin(
    BuildContext context,
    AccountController account,
    String userId,
  ) => [
    const Text(
      'This account is not an admin.',
      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 10),
    const Text(
      'If you own this app, open Firestore in the Firebase console and add a document to “admins” with this ID. Then check again.',
    ),
    const SizedBox(height: 14),
    Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: context.palette.recess,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              userId,
              key: const Key('admin-user-id'),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
            ),
          ),
          IconButton(
            tooltip: 'Copy ID',
            icon: const Icon(Icons.copy, size: 20),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: userId));
              if (context.mounted) _say(context, 'Copied.');
            },
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    FilledButton(
      onPressed: () async {
        await account.refreshAdmin();
        if (context.mounted && !account.isAdmin) {
          _say(context, 'Still not an admin.');
        }
      },
      child: const Text('Check again'),
    ),
  ];
}

/// Opened from a link, there is no earlier page to go back to.
Widget? _back(BuildContext context) => Navigator.canPop(context)
    ? null
    : IconButton(
        tooltip: 'Go to Today',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => context.go('/'),
      );

void _say(BuildContext context, String message) => ScaffoldMessenger.of(context)
  ..clearSnackBars()
  ..showSnackBar(SnackBar(content: Text(message)));

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// Opens a problem exactly as a learner sees it. Nothing done there is kept.
Future<void> previewAsLearner(
  BuildContext context,
  Catalog catalog,
  String problemId,
) async {
  final lesson = catalog.lesson(problemId);
  if (lesson == null) return;
  final store = PracticeStore(catalog: CatalogController(initial: catalog));
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          PracticeScreen(session: store.startOrResume(lesson), store: store),
    ),
  );
  // The page is still sliding away and reads the store until it is gone.
  Timer(const Duration(seconds: 1), store.dispose);
}

class AdminPanel extends StatefulWidget {
  const AdminPanel({
    super.key,
    required this.store,
    required this.service,
    required this.userId,
  });
  final PracticeStore store;
  final CatalogAdmin service;
  final String userId;

  @override
  State<AdminPanel> createState() => _AdminPanelState();
}

class _AdminPanelState extends State<AdminPanel> {
  late final _admin = AdminController(
    service: widget.service,
    userId: widget.userId,
    content: widget.store.content,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_admin.load());
  }

  @override
  void dispose() {
    _admin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _admin,
    builder: (context, _) => DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Admin'),
          leading: _back(context),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.center,
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Show & hide'),
              Tab(text: 'Problems'),
              Tab(text: 'History'),
            ],
          ),
        ),
        bottomNavigationBar: _admin.loading || _admin.loadError != null
            ? null
            : _PublishBar(admin: _admin),
        body: _admin.loading
            ? const Center(child: CircularProgressIndicator())
            : _admin.loadError != null
            ? _Problem(message: _admin.loadError!, onRetry: _admin.load)
            : TabBarView(
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _Overview(admin: _admin),
                  _Visibility(admin: _admin),
                  _Problems(admin: _admin),
                  _History(admin: _admin),
                ],
              ),
      ),
    ),
  );
}

class _Problem extends StatelessWidget {
  const _Problem({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          FilledButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}

class _PublishBar extends StatelessWidget {
  const _PublishBar({required this.admin});
  final AdminController admin;

  Future<void> _publish(BuildContext context) async {
    final issues = admin.draft.issues;
    if (issues.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Fix these first'),
          content: SingleChildScrollView(child: _Lines(issues)),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _PublishDialog(changes: admin.changes),
    );
    if (note == null) return;
    final done = await admin.publish(note);
    if (done && context.mounted) {
      _say(context, 'Published. Learners get it within 6 hours of use.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final failed = admin.conflict || admin.saveError != null;
    final status = admin.conflict
        ? 'Someone else changed this. Load their version to continue.'
        : admin.saveError ??
              (admin.publishing
                  ? 'Publishing…'
                  : admin.saving
                  ? 'Saving…'
                  : admin.hasChanges
                  ? 'Draft saved. Learners don’t see it yet.'
                  : 'No unpublished changes.');
    return Material(
      color: context.palette.sheet,
      shape: Border(top: BorderSide(color: context.palette.line)),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        status,
                        key: const Key('admin-status'),
                        style: TextStyle(
                          fontSize: 14,
                          color: failed
                              ? Theme.of(context).colorScheme.error
                              : context.palette.muted,
                        ),
                      ),
                    ),
                    if (admin.conflict)
                      FilledButton(
                        onPressed: admin.load,
                        child: const Text('Load latest'),
                      )
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (admin.saveError != null)
                            TextButton(
                              onPressed: admin.save,
                              child: const Text('Try again'),
                            ),
                          if (admin.hasChanges)
                            TextButton(
                              onPressed: admin.publishing
                                  ? null
                                  : () async {
                                      if (await confirm(
                                        context,
                                        title: 'Discard the draft?',
                                        message:
                                            'Everything goes back to what learners see now. New problems that were never published are deleted.',
                                        action: 'Discard',
                                      )) {
                                        admin.discard();
                                      }
                                    },
                              child: const Text('Discard'),
                            ),
                          const SizedBox(width: 8),
                          FilledButton(
                            key: const Key('admin-publish'),
                            onPressed: admin.hasChanges && !admin.publishing
                                ? () => _publish(context)
                                : null,
                            child: const Text('Publish'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PublishDialog extends StatefulWidget {
  const _PublishDialog({required this.changes});
  final List<String> changes;

  @override
  State<_PublishDialog> createState() => _PublishDialogState();
}

class _PublishDialogState extends State<_PublishDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Publish to all learners?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Lines(widget.changes),
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Note for the history (optional)',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('admin-publish-confirm'),
        onPressed: () => Navigator.pop(context, _note.text),
        child: const Text('Publish'),
      ),
    ],
  );
}

class _Lines extends StatelessWidget {
  const _Lines(this.lines);
  final List<String> lines;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final line in lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text('• $line'),
        ),
    ],
  );
}

/// A centered, scrolling page of the panel.
class _Page extends StatelessWidget {
  const _Page({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 40),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, [this.detail]);
  final String text;
  final String? detail;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            text,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
        ),
        if (detail case final detail?)
          Text(
            detail,
            style: TextStyle(fontSize: 14, color: context.palette.muted),
          ),
      ],
    ),
  );
}

String _date(DateTime? time) {
  if (time == null) return '';
  final local = time.toLocal();
  String two(int value) => '$value'.padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
}

class _Overview extends StatelessWidget {
  const _Overview({required this.admin});
  final AdminController admin;

  @override
  Widget build(BuildContext context) {
    final catalog = admin.draft;
    final rows = adminProblems(catalog);
    final issues = catalog.issues;
    final changes = admin.hasChanges ? admin.changes : const <String>[];
    int count(bool Function(AdminProblem) test) => rows.where(test).length;
    return _Page(
      children: [
        _Heading(
          admin.liveVersion == 0
              ? 'Nothing published yet'
              : 'Version ${admin.liveVersion} is live',
          admin.liveVersion == 0
              ? 'Learners see the settings that came with the app.'
              : 'Published ${_date(admin.publishedAt)}',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (label, value) in [
              (
                'Problems shown',
                count((row) => row.isShown && row.issue == null),
              ),
              ('Hidden', count((row) => !row.isShown)),
              ('Added by you', count((row) => row.isNew)),
              ('Edited', count((row) => row.isEdited)),
              ('Need their own hints', count((row) => row.needsGuide)),
            ])
              Container(
                width: 156,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.palette.sheet,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.palette.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$value',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        color: context.palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (issues.isNotEmpty) ...[
          const SizedBox(height: 24),
          const _Heading('Fix before publishing'),
          _Lines(issues),
        ],
        const SizedBox(height: 24),
        const _Heading('Waiting to publish'),
        changes.isEmpty
            ? Text(
                'No changes.',
                style: TextStyle(color: context.palette.muted),
              )
            : _Lines(changes),
        const SizedBox(height: 24),
        const _Heading('Hidden from learners'),
        _Lines([
          for (final key in catalog.hidden.toList()..sort())
            if (!key.startsWith('problem:')) catalogKeyName(key, catalog),
          if (count((row) => !row.isShown) case final hidden when hidden > 0)
            '$hidden ${hidden == 1 ? 'problem' : 'problems'}',
          if (catalog.hidden.isEmpty) 'Nothing',
        ]),
        const SizedBox(height: 24),
        Text(
          'Space used by your own problems: ${(catalog.size / Catalog.maxLength * 100).ceil()}%',
          style: TextStyle(fontSize: 14, color: context.palette.muted),
        ),
      ],
    );
  }
}

class _Visibility extends StatefulWidget {
  const _Visibility({required this.admin});
  final AdminController admin;

  @override
  State<_Visibility> createState() => _VisibilityState();
}

class _VisibilityState extends State<_Visibility>
    with AutomaticKeepAliveClientMixin {
  late final _announcement = TextEditingController(
    text: widget.admin.draft.announcement,
  );

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    widget.admin.addListener(_sync);
  }

  /// Discarding or restoring changes the text from outside.
  void _sync() {
    final next = widget.admin.draft.announcement;
    if (_announcement.text != next) _announcement.text = next;
  }

  @override
  void dispose() {
    widget.admin.removeListener(_sync);
    _announcement.dispose();
    super.dispose();
  }

  Widget _switch(
    String key,
    String title, {
    String? detail,
    bool enabled = true,
    bool nested = false,
  }) => SwitchListTile(
    key: Key('switch-$key'),
    contentPadding: EdgeInsets.only(left: nested ? 40 : 16, right: 12),
    dense: nested,
    title: Text(title),
    subtitle: detail == null ? null : Text(detail),
    value: widget.admin.draft.shows(key),
    onChanged: enabled ? (value) => widget.admin.setShown([key], value) : null,
  );

  Widget _group(List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 22),
    clipBehavior: Clip.antiAlias,
    child: Column(children: children),
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final admin = widget.admin, catalog = widget.admin.draft;
    final courses = catalog.shows(CatalogKey.courses);
    final patterns = catalog.shows(CatalogKey.patterns);
    return _Page(
      children: [
        const _Heading('Sections'),
        _group([
          _switch(
            CatalogKey.patterns,
            'Patterns',
            detail: 'Animated lessons for each problem pattern',
          ),
          if (patterns)
            ExpansionTile(
              tilePadding: const EdgeInsets.only(left: 40, right: 24),
              title: const Text(
                'Choose patterns',
                style: TextStyle(fontSize: 15),
              ),
              children: [
                for (final pattern in patternLessons)
                  _switch(
                    CatalogKey.pattern(pattern.title),
                    pattern.title,
                    nested: true,
                  ),
              ],
            ),
          const Divider(height: 1),
          _switch(
            CatalogKey.courses,
            'Courses',
            detail: 'Databases, backend, frontend and the shop project',
          ),
          if (courses) ...[
            for (final course in essentialsCourses)
              _switch(CatalogKey.course(course.id), course.title, nested: true),
            _switch(CatalogKey.lab, 'Shop project lab', nested: true),
          ],
          const Divider(height: 1),
          _switch(
            CatalogKey.check,
            'Quick interview check',
            detail: 'A short quiz that suggests where to start',
          ),
        ]),
        const _Heading(
          'Practice paths',
          'Learners on a hidden path move to the first visible one.',
        ),
        _group([
          for (final (index, path) in PracticePath.all.indexed) ...[
            if (index > 0) const Divider(height: 1),
            _switch(
              CatalogKey.path(path.index),
              path.name,
              detail: switch (catalog.pathLessons(path.index).length) {
                0 when path.index == PracticePath.added =>
                  'Appears when you add a problem',
                0 => 'All its problems are hidden',
                1 => '1 problem shown',
                final count => '$count problems shown',
              },
            ),
          ],
        ]),
        const _Heading(
          'Steps for new learners',
          '3 steps: understand, approach, code. 5 steps also ask for a hand trace and a look back. Learners can switch.',
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<int>(
            key: const Key('admin-steps'),
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 3, label: Text('3 steps')),
              ButtonSegment(value: 5, label: Text('5 steps')),
            ],
            selected: {catalog.defaultSteps},
            onSelectionChanged: (value) =>
                admin.change(admin.draft.copyWith(defaultSteps: value.first)),
          ),
        ),
        const SizedBox(height: 26),
        const _Heading('Announcement', 'Shown at the top of Today.'),
        TextField(
          key: const Key('admin-announcement'),
          controller: _announcement,
          maxLength: Catalog.maxAnnouncement,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Leave empty for no announcement',
          ),
          onChanged: (value) =>
              admin.change(admin.draft.copyWith(announcement: value)),
        ),
      ],
    );
  }
}

enum _Filter {
  all('All'),
  shown('Shown'),
  hidden('Hidden'),
  added('Added'),
  edited('Edited'),
  needsHints('Needs hints'),
  unfinished('Unfinished');

  const _Filter(this.label);
  final String label;

  bool matches(AdminProblem row) => switch (this) {
    all => true,
    shown => row.isShown,
    hidden => !row.isShown,
    added => row.isNew,
    edited => row.isEdited,
    needsHints => row.needsGuide,
    unfinished => row.issue != null,
  };
}

class _Problems extends StatefulWidget {
  const _Problems({required this.admin});
  final AdminController admin;

  @override
  State<_Problems> createState() => _ProblemsState();
}

class _ProblemsState extends State<_Problems>
    with AutomaticKeepAliveClientMixin {
  final _search = TextEditingController();
  _Filter _filter = _Filter.all;
  int? _path;

  @override
  bool get wantKeepAlive => true;

  AdminController get admin => widget.admin;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(CatalogProblem problem) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ProblemEditor(admin: admin, problem: problem),
      ),
    );
  }

  void _add() {
    if (admin.draft.problems.length >= Catalog.maxProblems) {
      return _say(context, 'You have reached ${Catalog.maxProblems} problems.');
    }
    unawaited(_open(CatalogProblem(id: newProblemId())));
  }

  void _edit(AdminProblem row) {
    final written = admin.draft.problem(row.id);
    final lesson = admin.draft.lesson(row.id);
    if (written == null && lesson == null) return;
    unawaited(
      _open(
        written ??
            CatalogProblem.from(
              lesson!,
              difficulty: row.difficulty.isEmpty ? 'Medium' : row.difficulty,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final query = _search.text.trim().toLowerCase();
    final inPath = _path == null
        ? null
        : {for (final item in PracticePath.builtIn(_path!)) item.id};
    final rows = [
      for (final row in adminProblems(admin.draft))
        if (_filter.matches(row) &&
            (inPath == null ||
                (_path == PracticePath.added
                    ? row.isNew
                    : inPath.contains(row.id))) &&
            '${row.title} ${row.pattern} ${row.difficulty}'
                .toLowerCase()
                .contains(query))
          row,
    ];
    final keys = [for (final row in rows) CatalogKey.problem(row.id)];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('admin-search'),
                          controller: _search,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Search title, pattern or difficulty',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.icon(
                        key: const Key('admin-add'),
                        onPressed: _add,
                        icon: const Icon(Icons.add, size: 20),
                        label: const Text('New'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final filter in _Filter.values)
                        ChoiceChip(
                          label: Text(filter.label),
                          selected: _filter == filter,
                          onSelected: (_) => setState(() => _filter = filter),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    children: [
                      DropdownButton<int?>(
                        value: _path,
                        underline: const SizedBox.shrink(),
                        items: [
                          const DropdownMenuItem(child: Text('Any path')),
                          for (final path in PracticePath.all)
                            DropdownMenuItem(
                              value: path.index,
                              child: Text(path.name),
                            ),
                        ],
                        onChanged: (value) => setState(() => _path = value),
                      ),
                      Text(
                        '${rows.length} ${rows.length == 1 ? 'problem' : 'problems'}',
                        style: TextStyle(color: context.palette.muted),
                      ),
                      TextButton(
                        onPressed: rows.any((row) => row.isShown)
                            ? () => admin.setShown(keys, false)
                            : null,
                        child: const Text('Hide these'),
                      ),
                      TextButton(
                        onPressed: rows.any((row) => !row.isShown)
                            ? () => admin.setShown(keys, true)
                            : null,
                        child: const Text('Show these'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (context, index) => _row(rows[index]),
            ),
            const SliverPadding(padding: EdgeInsets.only(bottom: 30)),
          ],
        ),
      ),
    );
  }

  Widget _row(AdminProblem row) => ListTile(
    key: Key('admin-row-${row.id}'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    title: Text(row.title.trim().isEmpty ? 'Untitled problem' : row.title),
    subtitle: Text(
      [
        row.pattern,
        if (row.difficulty.isNotEmpty) row.difficulty,
        if (row.isNew) 'Added by you',
        if (row.isEdited) 'Edited',
        if (row.needsGuide) 'Needs its own hints',
        if (row.issue != null) 'Unfinished',
      ].join(' · '),
      style: TextStyle(
        fontSize: 14,
        color: row.issue != null
            ? Theme.of(context).colorScheme.error
            : context.palette.muted,
      ),
    ),
    onTap: () => _edit(row),
    trailing: Switch(
      key: Key('show-${row.id}'),
      value: row.isShown,
      onChanged: (value) => admin.setShown([CatalogKey.problem(row.id)], value),
    ),
  );
}

class _History extends StatefulWidget {
  const _History({required this.admin});
  final AdminController admin;

  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  late Future<List<PublishedCatalog>> _versions = widget.admin.history();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _versions,
    builder: (context, found) {
      if (found.hasError) {
        return _Problem(
          message: 'Could not load the history.',
          onRetry: () => setState(() => _versions = widget.admin.history()),
        );
      }
      final versions = found.data;
      if (versions == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return _Page(
        children: [
          const _Heading(
            'Published versions',
            'Restoring copies a version into your draft. Check it, then publish.',
          ),
          if (versions.isEmpty) const Text('Nothing published yet.'),
          for (final version in versions)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  version.version == widget.admin.liveVersion
                      ? 'Version ${version.version} · live'
                      : 'Version ${version.version}',
                ),
                subtitle: Text(
                  [
                    _date(version.publishedAt),
                    if (version.note.isNotEmpty) version.note,
                  ].join(' · '),
                ),
                trailing: TextButton(
                  onPressed: () => _restore(version),
                  child: const Text('Restore'),
                ),
              ),
            ),
        ],
      );
    },
  );

  Future<void> _restore(PublishedCatalog version) async {
    if (!await confirm(
      context,
      title: 'Restore version ${version.version}?',
      message:
          'Your draft becomes a copy of that version. Learners see it after you publish.',
      action: 'Restore',
    )) {
      return;
    }
    try {
      widget.admin.restore(version);
      if (mounted) _say(context, 'Copied to your draft.');
    } on FormatException {
      if (mounted) _say(context, 'This version can’t be read by this app.');
    }
  }
}
