import 'package:flutter/material.dart';

import '../../features/coaching/session_controller.dart';
import '../../ui/looploom_theme.dart';
import '../../ui/readable_surface.dart';

class ShopLabStep {
  const ShopLabStep({
    required this.id,
    required this.area,
    required this.title,
    required this.scenario,
    required this.question,
    required this.options,
    required this.correct,
    required this.feedback,
    required this.explanation,
    required this.lessonId,
  });
  final String id, area, title, scenario, question, explanation, lessonId;
  final List<String> options, feedback;
  final int correct;
}

const shopLabSteps = <ShopLabStep>[
  ShopLabStep(
    id: 'lab-data-model',
    area: 'Database',
    title: 'Model customer orders',
    scenario: 'One customer may place many orders. Their email can change.',
    question: 'Where should the relationship live?',
    options: [
      'Store each order as a comma-separated value on the user row',
      'Add a stable user_id foreign key to each order',
      'Use the customer email as the order primary key',
    ],
    correct: 1,
    feedback: [
      'This makes each order hard to query and update independently.',
      'Correct. Each order references its customer by a stable key.',
      'Emails can change and one email may own many orders.',
    ],
    explanation:
        'A one-to-many relationship puts the foreign key on the many side. Keep the email as customer data, not the relationship key.',
    lessonId: 'relational-model',
  ),
  ShopLabStep(
    id: 'lab-data-constraints',
    area: 'Database',
    title: 'Protect product stock',
    scenario:
        'Stock must never be negative, even when two clients write at once.',
    question: 'Which safeguard belongs near the data?',
    options: [
      'Hide the Add button when stock is zero',
      'Add CHECK(stock >= 0) and use a guarded update',
      'Trust the quantity shown in the browser',
    ],
    correct: 1,
    feedback: [
      'Helpful for UX, but a client can be bypassed.',
      'Correct. The database constraint and guarded write protect concurrent changes.',
      'A browser value cannot enforce a database invariant.',
    ],
    explanation:
        'The UI can warn early. The database still needs a nonnegative constraint, and checkout should update only when sufficient stock exists.',
    lessonId: 'create-table',
  ),
  ShopLabStep(
    id: 'lab-data-transaction',
    area: 'Database',
    title: 'Commit checkout safely',
    scenario:
        'Checkout decreases stock and creates an order. The order insert may fail.',
    question: 'How should the two writes be handled?',
    options: [
      'Perform both in one transaction and roll back on failure',
      'Decrease stock now and retry order insertion tomorrow',
      'Let the frontend restore stock if it sees an error',
    ],
    correct: 0,
    feedback: [
      'Correct. Either both changes commit or neither does.',
      'This can leave stock reduced without an order.',
      'The frontend cannot reliably undo a committed database write.',
    ],
    explanation:
        'A transaction protects related database changes. Check the guarded stock update before committing the order.',
    lessonId: 'transactions',
  ),
  ShopLabStep(
    id: 'lab-api-validation',
    area: 'Backend',
    title: 'Validate cart quantity',
    scenario: 'The API receives quantity from a client you do not control.',
    question: 'Which check protects the endpoint?',
    options: [
      'Accept any value if the browser form validated it',
      'Require a safe integer in the allowed range on the server',
      'Convert every string to a number and store it',
    ],
    correct: 1,
    feedback: [
      'Client checks improve UX but do not secure the API.',
      'Correct. Validate type, range, and meaning at the server boundary.',
      'Silent conversion can accept surprising values and still lacks range checks.',
    ],
    explanation:
        'Treat request data as untrusted. Reject malformed or impossible quantities before writing, and check authorization separately.',
    lessonId: 'backend-validation',
  ),
  ShopLabStep(
    id: 'lab-api-ownership',
    area: 'Backend',
    title: 'Show an order detail',
    scenario:
        'A signed-in user requests /api/orders/42. Order 42 belongs to someone else.',
    question: 'What should the server do?',
    options: [
      'Return it because the caller is signed in',
      'Return it if the frontend hid the other orders',
      'Check ownership for this order and refuse access',
    ],
    correct: 2,
    feedback: [
      'Login establishes identity, not permission to every order.',
      'Frontend hiding is not server authorization.',
      'Correct. Check access to the specific resource on every request.',
    ],
    explanation:
        'Load the order with the verified caller ID or check a policy before returning data. A guessed URL must not expose another account.',
    lessonId: 'backend-authorization',
  ),
  ShopLabStep(
    id: 'lab-api-retry',
    area: 'Backend',
    title: 'Handle checkout retry',
    scenario:
        'The server created order 41, but the response was lost. The phone retries.',
    question: 'How can the API avoid a duplicate order?',
    options: [
      'Use a scoped idempotency key and replay the first result',
      'Assume the disabled button prevented a second request',
      'Create another order and delete one later',
    ],
    correct: 0,
    feedback: [
      'Correct. The same operation key returns the stored outcome.',
      'A timeout or app restart can cause another request.',
      'Deletion after the fact is unreliable and can repeat side effects.',
    ],
    explanation:
        'Store the operation key and result atomically with the order. A retry with the same user and key returns the first result.',
    lessonId: 'backend-idempotency',
  ),
  ShopLabStep(
    id: 'lab-ui-form',
    area: 'Frontend',
    title: 'Collect shipping details',
    scenario: 'A shopper must enter an email and postcode on a phone.',
    question: 'Which form gives the clearest interaction?',
    options: [
      'Two unlabeled text boxes with placeholders only',
      'Labeled fields with appropriate types and a submit button',
      'Clickable divs that imitate text inputs',
    ],
    correct: 1,
    feedback: [
      'Placeholders disappear and do not replace labels.',
      'Correct. Native controls give focus, labels, and useful browser behavior.',
      'Custom imitation controls lose built-in keyboard and form behavior.',
    ],
    explanation:
        'Use semantic form controls and labels. Validate on the client for feedback and again on the server for enforcement.',
    lessonId: 'frontend-forms',
  ),
  ShopLabStep(
    id: 'lab-ui-async',
    area: 'Frontend',
    title: 'Explain catalog failure',
    scenario: 'The product request failed while the catalog was loading.',
    question: 'What should the page show?',
    options: [
      'No products match your search',
      'A clear error with a retry action',
      'A spinner that never ends',
    ],
    correct: 1,
    feedback: [
      'Empty means a successful request returned no items.',
      'Correct. Failed and empty are different user states.',
      'An endless spinner hides the failure.',
    ],
    explanation:
        'Model loading, ready, empty, and error separately. Never call a failed request an empty result.',
    lessonId: 'frontend-async-states',
  ),
  ShopLabStep(
    id: 'lab-ui-confirmation',
    area: 'Frontend',
    title: 'Confirm an order honestly',
    scenario: 'The checkout request timed out after the user tapped Pay.',
    question: 'What is the safest immediate message?',
    options: [
      'Order complete!',
      'Order not confirmed; check status before retrying',
      'Payment failed, so start a second order',
    ],
    correct: 1,
    feedback: [
      'The server may not have responded, so success is unconfirmed.',
      'Correct. Reconcile with the server and use a safe retry key.',
      'A timeout does not prove failure; a second order could duplicate the purchase.',
    ],
    explanation:
        'Keep an uncertain state until the server confirms the order. Pair reconciliation with backend idempotency.',
    lessonId: 'frontend-offline',
  ),
];

class ShopLabScreen extends StatefulWidget {
  const ShopLabScreen({super.key, required this.store, this.onOpenLesson});
  final PracticeStore store;
  final ValueChanged<ShopLabStep>? onOpenLesson;
  @override
  State<ShopLabScreen> createState() => _ShopLabScreenState();
}

class _ShopLabScreenState extends State<ShopLabScreen> {
  final ScrollController _scroll = ScrollController();
  int _index = 0;
  int? _choice;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final completed = widget.store.preferences.completedEssentialsLessonIds;
    final next = shopLabSteps.indexWhere(
      (step) => !completed.contains(step.id),
    );
    _index = next < 0 ? 0 : next;
    _choice = _savedChoice(shopLabSteps[_index]);
  }

  int? _savedChoice(ShopLabStep step) {
    final value = int.tryParse(
      widget.store.preferences.essentialsResponses[step.id] ?? '',
    );
    return value != null && value >= 0 && value < step.options.length
        ? value
        : null;
  }

  void _show(int index) {
    setState(() {
      _index = index;
      _choice = _savedChoice(shopLabSteps[index]);
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _choose(int choice) async {
    if (_busy) return;
    setState(() {
      _choice = choice;
      _busy = true;
    });
    final step = shopLabSteps[_index];
    try {
      await widget.store.saveEssentialsResponse(step.id, '$choice');
      if (choice == step.correct) {
        await widget.store.setEssentialsLessonComplete(step.id, true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save this decision. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ReadableSurface(
    scale: widget.store.preferences.textScale,
    child: Scaffold(
      appBar: AppBar(title: const Text('Build a Shop lab')),
      body: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final step = shopLabSteps[_index];
          final completed =
              widget.store.preferences.completedEssentialsLessonIds;
          final doneCount = shopLabSteps
              .where((item) => completed.contains(item.id))
              .length;
          final correct = _choice == step.correct;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
                children: [
                  Text(
                    'PROJECT LAB · ${step.area.toUpperCase()}',
                    style: noteLabel.copyWith(color: context.palette.accent),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    step.title,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_index + 1} of ${shopLabSteps.length} decisions · $doneCount complete',
                    style: TextStyle(
                      fontSize: 15,
                      color: context.palette.muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: doneCount / shopLabSteps.length,
                  ),
                  const SizedBox(height: 23),
                  Text(
                    step.scenario,
                    style: const TextStyle(fontSize: 17, height: 1.55),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    step.question,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final (index, option) in step.options.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: OutlinedButton(
                        key: Key('lab-choice-$index'),
                        onPressed: _busy ? null : () => _choose(index),
                        style: OutlinedButton.styleFrom(
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          side: BorderSide(
                            color: _choice == index
                                ? context.palette.accent
                                : context.palette.line,
                            width: _choice == index ? 2 : 1,
                          ),
                        ),
                        child: Text(
                          option,
                          style: const TextStyle(fontSize: 16, height: 1.4),
                        ),
                      ),
                    ),
                  if (_choice != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      key: const Key('lab-feedback'),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.palette.accentWash,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        step.feedback[_choice!],
                        style: const TextStyle(fontSize: 16, height: 1.5),
                      ),
                    ),
                    if (correct) ...[
                      const SizedBox(height: 12),
                      Text(
                        step.explanation,
                        style: const TextStyle(fontSize: 16, height: 1.5),
                      ),
                      const SizedBox(height: 15),
                      if (_index < shopLabSteps.length - 1)
                        FilledButton.icon(
                          key: const Key('lab-next'),
                          onPressed: () => _show(_index + 1),
                          icon: const Icon(Icons.arrow_forward),
                          label: const Text('Next decision'),
                        )
                      else
                        const Text(
                          'Lab complete. You connected data, API, and UI decisions.',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ],
                  const SizedBox(height: 14),
                  TextButton.icon(
                    onPressed: widget.onOpenLesson == null
                        ? null
                        : () => widget.onOpenLesson!(step),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Review related lesson'),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'JUMP TO A DECISION',
                    style: noteLabel.copyWith(color: context.palette.muted),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (index, item) in shopLabSteps.indexed)
                        ActionChip(
                          label: Text(
                            '${index + 1}${completed.contains(item.id) ? ' ✓' : ''}',
                          ),
                          onPressed: () => _show(index),
                        ),
                    ],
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
