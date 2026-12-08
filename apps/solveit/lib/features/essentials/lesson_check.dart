import 'package:flutter/material.dart';

import '../../features/coaching/session_controller.dart';
import '../../ui/looploom_theme.dart';

class LessonCheck extends StatefulWidget {
  const LessonCheck({
    super.key,
    required this.id,
    required this.question,
    required this.answer,
    required this.store,
    this.nextTitle,
    this.onNext,
  });
  final String id, question, answer;
  final PracticeStore store;
  final String? nextTitle;
  final VoidCallback? onNext;

  @override
  State<LessonCheck> createState() => _LessonCheckState();
}

class _LessonCheckState extends State<LessonCheck> {
  late final TextEditingController _response;
  bool _revealed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _response = TextEditingController(
      text: widget.store.preferences.essentialsResponses[widget.id] ?? '',
    );
  }

  @override
  void dispose() {
    _response.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.store.saveEssentialsResponse(widget.id, _response.text);
      if (mounted) {
        setState(() => _revealed = true);
        FocusScope.of(context).unfocus();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save your response. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _complete(bool done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.store.setEssentialsLessonComplete(widget.id, done);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save progress. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final saved = widget.store.preferences.essentialsResponses[widget.id];
      final done = widget.store.preferences.completedEssentialsLessonIds
          .contains(widget.id);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.question,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('essentials-response'),
            controller: _response,
            minLines: 3,
            maxLines: 7,
            maxLength: 4000,
            decoration: const InputDecoration(
              labelText: 'Your answer',
              hintText: 'Explain it in your own words…',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _busy ? null : _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(
              saved == null ? 'Save and compare' : 'Update my answer',
            ),
          ),
          if (saved != null) ...[
            const SizedBox(height: 10),
            Text(
              'Your answer is saved on this device.',
              style: TextStyle(fontSize: 14, color: context.palette.muted),
            ),
          ],
          if (!_revealed && saved == null) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => setState(() => _revealed = true),
              child: const Text('Skip writing and reveal example answer'),
            ),
          ],
          if (saved != null && !_revealed) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => setState(() => _revealed = true),
              child: const Text('Reveal example answer'),
            ),
          ],
          AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            child: _revealed
                ? Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(17),
                      decoration: BoxDecoration(
                        color: context.palette.accentWash,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Example answer',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.answer,
                            style: const TextStyle(fontSize: 16, height: 1.6),
                          ),
                        ],
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          if (_revealed) ...[
            const SizedBox(height: 18),
            Text(
              saved == null
                  ? 'You can still write an answer above and save it for later review.'
                  : 'Compare your answer with the example. What did you include or miss?',
              style: TextStyle(
                fontSize: 15,
                height: 1.5,
                color: context.palette.muted,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : () => _complete(!done),
              icon: Icon(done ? Icons.check_circle : Icons.check),
              label: Text(done ? 'Completed · tap to undo' : 'Mark reviewed'),
            ),
            if (done && widget.onNext != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: widget.onNext,
                icon: const Icon(Icons.arrow_forward),
                label: Text('Next: ${widget.nextTitle}'),
              ),
            ],
          ],
        ],
      );
    },
  );
}
