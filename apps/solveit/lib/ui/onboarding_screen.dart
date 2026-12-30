import 'package:flutter/material.dart';

import '../domain/learner_preferences.dart';
import '../domain/lesson.dart';
import '../features/coaching/session_controller.dart';
import 'app_theme.dart';
import 'readable_surface.dart';

/// Two questions, then a path. Everything else lives in Settings.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.store});
  final PracticeStore store;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _starts = <(String, ExperienceLevel, int, String)>[
    ('I’m new to this', ExperienceLevel.beginner, 2, 'Starter 30'),
    ('I’ve practiced a little', ExperienceLevel.intermediate, 3, 'Blind 75'),
    (
      'My interview is this week',
      ExperienceLevel.intermediate,
      5,
      'One-week plan',
    ),
    ('I just need a refresher', ExperienceLevel.experienced, 3, 'Blind 75'),
  ];

  // Leaves out answers that lead to a hidden path.
  late final _choices = [
    for (final start in _starts)
      if (widget.store.catalog.path(start.$3).index == start.$3) start,
  ];

  int? _start;
  late CodeLanguage _language = widget.store.preferences.preferredLanguage;
  bool _saving = false;

  Future<void> _finish({required bool skip}) async {
    if (_saving) return;
    setState(() => _saving = true);
    final old = widget.store.preferences;
    try {
      await widget.store.updatePreferences(
        skip
            ? old.copyWith(onboardingSeen: true)
            : old.copyWith(
                onboardingSeen: true,
                experienceLevel: _choices[_start!].$2,
                selectedTrack: _choices[_start!].$3,
                preferredLanguage: _language,
              ),
      );
      if (mounted) Navigator.of(context).pop(false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That didn’t save. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ReadableSurface(
    scale: widget.store.preferences.textScale,
    child: Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: _saving ? null : () => _finish(skip: true),
            child: const Text('Skip'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: [
                _question('Where are you today?'),
                for (final (index, start) in _choices.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _option(
                      label: start.$1,
                      selected: _start == index,
                      onTap: () => setState(() => _start = index),
                    ),
                  ),
                const SizedBox(height: 24),
                _question('Which language do you use?'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final language in CodeLanguage.values)
                      ChoiceChip(
                        label: Text(language.label),
                        selected: _language == language,
                        onSelected: (_) => setState(() => _language = language),
                      ),
                  ],
                ),
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: _start == null || _saving
                      ? null
                      : () => _finish(skip: false),
                  child: Text(
                    _start == null
                        ? 'Choose where you are'
                        : 'Start with ${_choices[_start!].$4}',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'You can change this any time.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: context.palette.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _question(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -.4,
        ),
      ),
    ),
  );

  Widget _option({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => Semantics(
    inMutuallyExclusiveGroup: true,
    selected: selected,
    button: true,
    child: Material(
      color: selected ? context.palette.accentWash : context.palette.sheet,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? context.palette.accent : context.palette.line,
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Text(
            label,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    ),
  );
}
