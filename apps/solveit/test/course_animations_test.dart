import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reasonmint/features/coaching/session_controller.dart';
import 'package:reasonmint/features/essentials/course_animations.dart';
import 'package:reasonmint/features/essentials/engineering_course.dart';
import 'package:reasonmint/features/essentials/engineering_lesson_screen.dart';
import 'package:reasonmint/features/essentials/sql_course.dart';
import 'package:reasonmint/features/essentials/sql_lesson_screen.dart';
import 'package:reasonmint/features/patterns/dry_run.dart';
import 'package:reasonmint/ui/app_theme.dart';

void main() {
  final code = {
    for (final lesson in sqlLessons) lesson.id: lesson.sql,
    for (final lesson in [...backendLessons, ...frontendLessons])
      lesson.id: lesson.code,
  };

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final roboto = FontLoader('Roboto');
    for (final weight in ['regular', 'medium', 'bold']) {
      final bytes = File('assets/fonts/roboto-$weight.ttf').readAsBytesSync();
      roboto.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await roboto.load();
  });

  test('every course lesson has its own animation', () {
    expect(courseAnimations.keys.toSet(), code.keys.toSet());
    expect(courseAnimations.values.toSet(), hasLength(courseAnimations.length));
  });

  test('every animation points at real code and stays readable', () {
    double widthOf(Actor actor) {
      final painter = TextPainter(
        text: TextSpan(
          text: actor.label,
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: actor.size,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final problems = <String>{};
    for (final MapEntry(key: id, value: scene) in courseAnimations.entries) {
      final run = scene();
      final lines = code[id]!.split('\n');
      if (run.steps.length < 4 || run.steps.length > 8) {
        problems.add('$id: ${run.steps.length} steps');
      }
      if (!run.steps.any((step) => step.code.isNotEmpty)) {
        problems.add('$id: shows no code');
      }
      for (final step in run.steps) {
        final where = '$id / ${step.title}';
        if (step.note.length > 130) problems.add('$where: long note');
        for (final part in step.code) {
          final found = lines.where((line) => line.contains(part)).length;
          if (found != 1) problems.add('$where: $found lines match "$part"');
        }
        for (final actor in step.actors.values) {
          final text = widthOf(actor);
          final wide = actor.look == Look.text ? text : actor.w;
          final tall = actor.look == Look.text ? 14 : actor.h;
          if (actor.x - wide / 2 < 0 ||
              actor.x + wide / 2 > DryRun.width ||
              actor.y - tall / 2 < 0 ||
              actor.y + tall / 2 > run.height) {
            problems.add('$where: ${actor.id} leaves the stage');
          }
          if (actor.look == Look.box && text > actor.w - 4) {
            problems.add(
              '$where: "${actor.label}" is ${text.round()} wide in ${actor.w.round()}',
            );
          }
        }
        for (final link in step.links.values) {
          for (final end in [link.a, link.b]) {
            if (!step.actors.containsKey(end)) {
              problems.add('$where: ${link.id} has no $end');
            }
          }
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  testWidgets('every animation plays on a small phone in light and dark', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = PracticeStore();
    final screens = <String, Widget>{
      for (final lesson in sqlLessons)
        lesson.id: SqlLessonScreen(lesson: lesson, store: store),
      for (final lesson in [...backendLessons, ...frontendLessons])
        lesson.id: EngineeringLessonScreen(lesson: lesson, store: store),
    };
    for (final (i, MapEntry(key: id, value: screen))
        in screens.entries.indexed) {
      final steps = courseAnimations[id]!().steps;
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(id),
          theme: studyTheme(i.isEven ? Brightness.light : Brightness.dark),
          home: screen,
        ),
      );
      await tester.tap(find.text('Watch'));
      await tester.pumpAndSettle();
      for (final step in steps.skip(1)) {
        await tester.tap(find.byTooltip('Next step'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(find.text(step.title), findsOneWidget, reason: id);
        expect(tester.takeException(), isNull, reason: '$id: ${step.title}');
      }
      expect(find.text('Replay'), findsOneWidget, reason: id);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await store.close();
  });
}
