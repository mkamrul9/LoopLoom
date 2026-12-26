import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/coaching/session_controller.dart';
import '../../ui/app_theme.dart';
import '../../ui/readable_surface.dart';
import '../patterns/dry_run.dart';
import 'course_animations.dart';
import 'lesson_check.dart';
import 'engineering_course.dart';

class EngineeringLessonScreen extends StatefulWidget {
  const EngineeringLessonScreen({
    super.key,
    required this.lesson,
    required this.store,
    this.onNext,
  });

  final EngineeringLesson lesson;
  final PracticeStore store;
  final ValueChanged<EngineeringLesson>? onNext;

  @override
  State<EngineeringLessonScreen> createState() =>
      _EngineeringLessonScreenState();
}

class _EngineeringLessonScreenState extends State<EngineeringLessonScreen>
    with TickerProviderStateMixin {
  static const _watch = 2;
  late final TabController _tabs;
  late final _player = DryRunPlayer(
    courseAnimations[widget.lesson.id]!(),
    this,
  );

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
    _tabs.addListener(() {
      if (_tabs.index != _watch) _player.pause();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _player.dispose();
    _tabs.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _player.reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  @override
  Widget build(BuildContext context) => ReadableSurface(
    scale: widget.store.preferences.textScale,
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.lesson.title, overflow: TextOverflow.ellipsis),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Learn'),
            Tab(text: 'Code'),
            Tab(text: 'Watch'),
            Tab(text: 'In software'),
            Tab(text: 'Check'),
          ],
        ),
      ),
      bottomNavigationBar: _tabs.index == _watch
          ? SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: DryRunControls(player: _player),
                  ),
                ),
              ),
            )
          : null,
      body: TabBarView(
        controller: _tabs,
        children: [
          _panel([
            _label('CONCEPT'),
            _heading(widget.lesson.summary),
            _body(widget.lesson.concept),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () {
                  _tabs.animateTo(_watch);
                  _player.start();
                },
                icon: const Icon(Icons.play_arrow_outlined),
                label: const Text('Watch it run'),
              ),
            ),
            _section('Why it matters', widget.lesson.why),
            _section('When to use it', widget.lesson.when),
            _section('How it works', widget.lesson.how),
            _section('Watch for', widget.lesson.pitfall),
          ]),
          _panel([
            _label(widget.lesson.codeLabel),
            _heading('Work through the example'),
            _code(widget.lesson.code),
            _section('Expected result', widget.lesson.result),
            _body(
              'These focused examples show the key idea. Snippets that reference a store, router, or UI helper assume that surrounding application adapter.',
            ),
          ]),
          _panel([
            DryRunView(
              player: _player,
              code: widget.lesson.code,
              codeTitle: 'Code for this step',
            ),
          ]),
          _panel([
            _label('IN A REAL APPLICATION'),
            _heading('Where you would use it'),
            _body(widget.lesson.application),
            const SizedBox(height: 18),
            _heading('Application code'),
            _code(widget.lesson.appCode),
            _section('Another approach', widget.lesson.alternative),
            _section('Common mistake', widget.lesson.pitfall),
            _body(
              'Application snippets focus on the lesson boundary. Adapt helper names, dependencies, and error handling to your own project.',
            ),
          ]),
          _panel([
            LessonCheck(
              id: widget.lesson.id,
              question: widget.lesson.check,
              answer: widget.lesson.answer,
              store: widget.store,
              nextTitle: _nextLesson?.title,
              onNext: _nextLesson == null || widget.onNext == null
                  ? null
                  : () => widget.onNext!(_nextLesson!),
            ),
          ]),
        ],
      ),
    ),
  );

  EngineeringLesson? get _nextLesson {
    final lessons = widget.lesson.id.startsWith('backend-')
        ? backendLessons
        : frontendLessons;
    final index = lessons.indexWhere((item) => item.id == widget.lesson.id);
    return index >= 0 && index + 1 < lessons.length ? lessons[index + 1] : null;
  }

  Widget _panel(List<Widget> children) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
        children: children,
      ),
    ),
  );

  Widget _label(String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(value, style: noteLabel),
  );

  Widget _heading(String value) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text(
      value,
      style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600),
    ),
  );

  Widget _body(String value) =>
      Text(value, style: const TextStyle(fontSize: 16, height: 1.6));

  Widget _section(String title, String body) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 5),
        _body(body),
      ],
    ),
  );

  Widget _code(String code) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: code));
            if (mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Code copied')));
            }
          },
          icon: const Icon(Icons.copy_outlined, size: 18),
          label: const Text('Copy code'),
        ),
      ),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.palette.recess,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.palette.line),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SelectableText(
            code,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 15,
              height: 1.6,
            ),
          ),
        ),
      ),
    ],
  );
}
