import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/lesson.dart';
import '../../ui/app_theme.dart';
import 'dry_run.dart';
import 'pattern_dry_runs.dart';

part 'pattern_lessons_extra.dart';
part 'pattern_templates.dart';

/// The learning library defines its own coverage; problem roadmaps can link to
/// these ideas, but do not determine which lessons exist here.
const patternLearningFamilies = <String>[
  'Arrays & hashing',
  'Two pointers',
  'Sliding window',
  'Binary search',
  'Linked lists',
  'Stacks',
  'Trees',
  'Tries',
  'Backtracking',
  'Heaps',
  'Graphs',
  'Advanced graphs',
  '1-D dynamic programming',
  '2-D dynamic programming',
  'Greedy',
  'Intervals',
  'Bit manipulation',
  'Math & geometry',
];

class PatternLesson {
  const PatternLesson({
    required this.category,
    required this.title,
    required this.cue,
    required this.concept,
    required this.recognize,
    required this.whenToUse,
    required this.softwareUse,
    required this.watchFor,
    required this.example,
    this.problemSlug,
    required this.dryRun,
    required this.code,
  });

  final String category,
      title,
      cue,
      concept,
      recognize,
      whenToUse,
      softwareUse,
      watchFor,
      example;
  final String? problemSlug;

  /// Runs the example and records it as an animation.
  final DryRun Function() dryRun;
  final Map<CodeLanguage, String> code;
}

const patternLessons = <PatternLesson>[
  PatternLesson(
    category: 'Arrays & hashing',
    title: 'Hash map lookup',
    cue: 'Remember what you have already seen.',
    concept:
        'A map turns a search through earlier values into a direct lookup. Store only the information the next item needs.',
    recognize:
        'Look for complements, counts, duplicates, or repeated questions about values already scanned.',
    whenToUse:
        'You need to find a complement, count frequencies, or remember the first position of a value.',
    softwareUse:
        'A backend can deduplicate incoming event IDs or find a cached user record by ID without rescanning a list.',
    watchFor:
        'Check the map before inserting the current value when an element must not pair with itself.',
    example: 'Find two values that add to 9 in [3, 8, 2, 7].',
    problemSlug: 'two-sum',
    dryRun: hashMapRun,
    code: {
      CodeLanguage.python:
          'def two_sum(nums, target):\n    seen = {}\n    for i, value in enumerate(nums):\n        need = target - value\n        if need in seen:\n            return [seen[need], i]\n        seen[value] = i\n    return []',
      CodeLanguage.cpp:
          'vector<int> twoSum(const vector<int>& nums, int target) {\n    unordered_map<int, int> seen;\n    for (int i = 0; i < (int)nums.size(); ++i) {\n        int need = target - nums[i];\n        if (seen.count(need)) return {seen[need], i};\n        seen[nums[i]] = i;\n    }\n    return {};\n}',
      CodeLanguage.javascript:
          'function twoSum(nums, target) {\n  const seen = new Map();\n  for (let i = 0; i < nums.length; i++) {\n    const need = target - nums[i];\n    if (seen.has(need)) return [seen.get(need), i];\n    seen.set(nums[i], i);\n  }\n  return [];\n}',
      CodeLanguage.typescript:
          'function twoSum(nums: number[], target: number): number[] {\n  const seen = new Map<number, number>();\n  for (let i = 0; i < nums.length; i++) {\n    const need = target - nums[i];\n    if (seen.has(need)) return [seen.get(need)!, i];\n    seen.set(nums[i], i);\n  }\n  return [];\n}',
    },
  ),
  PatternLesson(
    category: 'Two pointers',
    title: 'Two pointers',
    cue: 'Move the boundary that can improve the answer.',
    concept:
        'Keep two positions and use an ordering rule to discard impossible choices. Each move must be justified by an invariant.',
    recognize:
        'The input is sorted, or comparing two ends tells you which side to move.',
    whenToUse:
        'The data is sorted, or a comparison at both ends tells you which side can be discarded.',
    softwareUse:
        'A search service can merge two sorted result lists with one pointer in each list.',
    watchFor:
        'Use left < right when the same element cannot be used twice. Explain why a pointer move cannot skip the answer.',
    example: 'Find a pair summing to 11 in sorted [1, 3, 4, 7, 9].',
    problemSlug: 'two-sum-ii-input-array-is-sorted',
    dryRun: twoPointersRun,
    code: {
      CodeLanguage.python:
          'def sorted_pair(nums, target):\n    left, right = 0, len(nums) - 1\n    while left < right:\n        total = nums[left] + nums[right]\n        if total == target: return [left, right]\n        if total < target: left += 1\n        else: right -= 1\n    return []',
      CodeLanguage.cpp:
          'vector<int> sortedPair(const vector<int>& nums, int target) {\n    int left = 0, right = (int)nums.size() - 1;\n    while (left < right) {\n        int sum = nums[left] + nums[right];\n        if (sum == target) return {left, right};\n        if (sum < target) ++left; else --right;\n    }\n    return {};\n}',
      CodeLanguage.javascript:
          'function sortedPair(nums, target) {\n  let left = 0, right = nums.length - 1;\n  while (left < right) {\n    const sum = nums[left] + nums[right];\n    if (sum === target) return [left, right];\n    if (sum < target) left++; else right--;\n  }\n  return [];\n}',
      CodeLanguage.typescript:
          'function sortedPair(nums: number[], target: number): number[] {\n  let left = 0, right = nums.length - 1;\n  while (left < right) {\n    const sum = nums[left] + nums[right];\n    if (sum === target) return [left, right];\n    if (sum < target) left++; else right--;\n  }\n  return [];\n}',
    },
  ),
  PatternLesson(
    category: 'Sliding window',
    title: 'Sliding window',
    cue: 'Update a range instead of rebuilding it.',
    concept:
        'Keep a contiguous window and maintain a small summary as one item leaves and another enters. The example uses a fixed window; variable windows also need a clear validity rule.',
    recognize:
        'The question says contiguous subarray or substring, and asks for a fixed length, longest, or shortest valid range.',
    whenToUse:
        'The question asks about a contiguous subarray or substring, especially with a fixed length or a condition that changes as the range grows.',
    softwareUse:
        'Monitoring software computes rolling averages from recent samples without summing the whole window again.',
    watchFor:
        'Handle input shorter than the window and include the very first window in the answer.',
    example:
        'Find the maximum average of any 3 adjacent values in [2, 1, 5, 1, 3, 2].',
    problemSlug: 'maximum-average-subarray-i',
    dryRun: slidingWindowRun,
    code: {
      CodeLanguage.python:
          'def max_average(nums, k):\n    if k <= 0 or k > len(nums): return None\n    window = sum(nums[:k])\n    best = window\n    for right in range(k, len(nums)):\n        window += nums[right] - nums[right - k]\n        best = max(best, window)\n    return best / k',
      CodeLanguage.cpp:
          'double maxAverage(const vector<int>& nums, int k) {\n    if (k <= 0 || k > (int)nums.size()) throw invalid_argument("k");\n    int window = 0;\n    for (int i = 0; i < k; ++i) window += nums[i];\n    int best = window;\n    for (int r = k; r < (int)nums.size(); ++r) {\n        window += nums[r] - nums[r - k];\n        best = max(best, window);\n    }\n    return (double)best / k;\n}',
      CodeLanguage.javascript:
          'function maxAverage(nums, k) {\n  if (k <= 0 || k > nums.length) return null;\n  let window = nums.slice(0, k).reduce((a, b) => a + b, 0);\n  let best = window;\n  for (let r = k; r < nums.length; r++) {\n    window += nums[r] - nums[r - k];\n    best = Math.max(best, window);\n  }\n  return best / k;\n}',
      CodeLanguage.typescript:
          'function maxAverage(nums: number[], k: number): number | null {\n  if (k <= 0 || k > nums.length) return null;\n  let window = nums.slice(0, k).reduce((a, b) => a + b, 0);\n  let best = window;\n  for (let r = k; r < nums.length; r++) {\n    window += nums[r] - nums[r - k];\n    best = Math.max(best, window);\n  }\n  return best / k;\n}',
    },
  ),
  PatternLesson(
    category: 'Binary search',
    title: 'Binary search',
    cue: 'Discard half using a monotonic rule.',
    concept:
        'Maintain an inclusive search interval. Compare the middle with a target, then discard the half that cannot contain the answer.',
    recognize:
        'Values are sorted, or a yes/no condition changes only once across a range of candidate answers.',
    whenToUse:
        'The input is sorted or the possible answers follow a monotonic yes/no condition.',
    softwareUse:
        'A log viewer can seek the first event at or after a timestamp in an ordered index.',
    watchFor:
        'State whether high is inclusive. Update low to mid + 1 or high to mid - 1 so the interval shrinks.',
    example: 'Find 9 in sorted [1, 3, 5, 7, 9, 11, 13, 15].',
    problemSlug: 'binary-search',
    dryRun: binarySearchRun,
    code: {
      CodeLanguage.python:
          'def binary_search(nums, target):\n    low, high = 0, len(nums) - 1\n    while low <= high:\n        mid = (low + high) // 2\n        if nums[mid] == target: return mid\n        if nums[mid] < target: low = mid + 1\n        else: high = mid - 1\n    return -1',
      CodeLanguage.cpp:
          'int binarySearch(const vector<int>& nums, int target) {\n    int low = 0, high = (int)nums.size() - 1;\n    while (low <= high) {\n        int mid = low + (high - low) / 2;\n        if (nums[mid] == target) return mid;\n        if (nums[mid] < target) low = mid + 1;\n        else high = mid - 1;\n    }\n    return -1;\n}',
      CodeLanguage.javascript:
          'function binarySearch(nums, target) {\n  let low = 0, high = nums.length - 1;\n  while (low <= high) {\n    const mid = low + Math.floor((high - low) / 2);\n    if (nums[mid] === target) return mid;\n    if (nums[mid] < target) low = mid + 1;\n    else high = mid - 1;\n  }\n  return -1;\n}',
      CodeLanguage.typescript:
          'function binarySearch(nums: number[], target: number): number {\n  let low = 0, high = nums.length - 1;\n  while (low <= high) {\n    const mid = low + Math.floor((high - low) / 2);\n    if (nums[mid] === target) return mid;\n    if (nums[mid] < target) low = mid + 1;\n    else high = mid - 1;\n  }\n  return -1;\n}',
    },
  ),
  PatternLesson(
    category: 'Graphs',
    title: 'Graph traversal',
    cue: 'Visit each reachable state once.',
    concept:
        'Model states as nodes and connections as edges. Breadth-first search keeps a queue so nearby states are visited before distant ones.',
    recognize:
        'The input describes connections, cells, or moves, and asks what is reachable or how many steps away.',
    whenToUse:
        'The problem describes connections, reachability, shortest unweighted paths, or a grid you can move through.',
    softwareUse:
        'A dependency explorer walks services connected to a failed service to show what may be affected.',
    watchFor:
        'Mark a node visited when adding it to the queue, so two neighbors cannot enqueue it twice.',
    example: 'Start at A with edges A–B, A–C, B–D, C–E. Visit in BFS order.',
    problemSlug: 'number-of-islands',
    dryRun: graphRun,
    code: {
      CodeLanguage.python:
          'from collections import deque\ndef bfs(graph, start):\n    queue = deque([start])\n    seen = {start}\n    order = []\n    while queue:\n        node = queue.popleft()\n        order.append(node)\n        for neighbor in graph[node]:\n            if neighbor not in seen:\n                seen.add(neighbor)\n                queue.append(neighbor)\n    return order',
      CodeLanguage.cpp:
          'vector<int> bfs(const vector<vector<int>>& graph, int start) {\n    queue<int> pending; pending.push(start);\n    vector<bool> seen(graph.size(), false); seen[start] = true;\n    vector<int> order;\n    while (!pending.empty()) {\n        int node = pending.front(); pending.pop();\n        order.push_back(node);\n        for (int next : graph[node]) if (!seen[next]) {\n            seen[next] = true; pending.push(next);\n        }\n    }\n    return order;\n}',
      CodeLanguage.javascript:
          'function bfs(graph, start) {\n  const queue = [start], seen = new Set([start]), order = [];\n  for (let head = 0; head < queue.length; head++) {\n    const node = queue[head];\n    order.push(node);\n    for (const next of graph[node]) {\n      if (!seen.has(next)) { seen.add(next); queue.push(next); }\n    }\n  }\n  return order;\n}',
      CodeLanguage.typescript:
          'function bfs(graph: number[][], start: number): number[] {\n  const queue = [start], seen = new Set<number>([start]);\n  const order: number[] = [];\n  for (let head = 0; head < queue.length; head++) {\n    const node = queue[head];\n    order.push(node);\n    for (const next of graph[node]) {\n      if (!seen.has(next)) { seen.add(next); queue.push(next); }\n    }\n  }\n  return order;\n}',
    },
  ),
  PatternLesson(
    category: '1-D dynamic programming',
    title: 'Dynamic programming',
    cue: 'Reuse answers to smaller states.',
    concept:
        'Define what one state means, its base cases, and how earlier states produce the next one. Store each answer once.',
    recognize:
        'The same smaller question repeats, and an answer for position i depends on earlier positions.',
    whenToUse:
        'The same subproblem appears repeatedly and the answer can be built from smaller answers.',
    softwareUse:
        'A parser or planner can memoize repeated subproblems instead of recomputing the same state.',
    watchFor:
        'Write the base cases before the recurrence. Check the smallest allowed input.',
    example: 'Count ways to reach stair 5 using moves of 1 or 2 steps.',
    problemSlug: 'climbing-stairs',
    dryRun: stairsRun,
    code: {
      CodeLanguage.python:
          'def climb_stairs(n):\n    previous, current = 1, 1\n    for _ in range(2, n + 1):\n        previous, current = current, previous + current\n    return current',
      CodeLanguage.cpp:
          'int climbStairs(int n) {\n    int previous = 1, current = 1;\n    for (int step = 2; step <= n; ++step) {\n        int next = previous + current;\n        previous = current; current = next;\n    }\n    return current;\n}',
      CodeLanguage.javascript:
          'function climbStairs(n) {\n  let previous = 1, current = 1;\n  for (let step = 2; step <= n; step++) {\n    [previous, current] = [current, previous + current];\n  }\n  return current;\n}',
      CodeLanguage.typescript:
          'function climbStairs(n: number): number {\n  let previous = 1, current = 1;\n  for (let step = 2; step <= n; step++) {\n    [previous, current] = [current, previous + current];\n  }\n  return current;\n}',
    },
  ),
  ...extraPatternLessons,
];

/// The lesson that shows the idea behind a problem's pattern name, or null
/// when none of them fits.
PatternLesson? patternLessonFor(String pattern) {
  const keys = [
    ('trie', 'Tries'),
    ('linked', 'Linked lists'),
    ('window', 'Sliding window'),
    ('two pointer', 'Two pointers'),
    ('binary search', 'Binary search'),
    ('stack', 'Stacks'),
    ('tree', 'Trees'),
    ('heap', 'Heaps'),
    ('backtrack', 'Backtracking'),
    ('interval', 'Intervals'),
    ('graph', 'Graphs'),
    ('grid', 'Graphs'),
    ('dynamic', '1-D dynamic programming'),
    ('greedy', 'Greedy'),
    ('bit', 'Bit manipulation'),
    ('hash', 'Arrays & hashing'),
    ('map', 'Arrays & hashing'),
    ('frequency', 'Arrays & hashing'),
  ];
  final name = pattern.toLowerCase();
  final category = patternLearningFamilies.contains(pattern)
      ? pattern
      : keys.where((key) => name.contains(key.$1)).firstOrNull?.$2;
  return patternLessons
      .where((lesson) => lesson.category == category)
      .firstOrNull;
}

class PatternLibrary extends StatefulWidget {
  const PatternLibrary({
    super.key,
    this.onPractice,
    this.canPractice,
    this.isShown,
  });
  final ValueChanged<PatternLesson>? onPractice;

  /// Leave out to allow every pattern.
  final bool Function(PatternLesson)? canPractice, isShown;

  @override
  State<PatternLibrary> createState() => _PatternLibraryState();
}

class _PatternLibraryState extends State<PatternLibrary> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final shown = patternLessons
        .where(
          (lesson) =>
              (widget.isShown?.call(lesson) ?? true) &&
              (query.isEmpty ||
                  '${lesson.category} ${lesson.title} ${lesson.cue}'
                      .toLowerCase()
                      .contains(query)),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const Key('pattern-search'),
          controller: _searchController,
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear pattern search',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                  ),
            hintText: 'Find a pattern',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 680 ? 2 : 1;
            final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final pattern in shown)
                  SizedBox(
                    width: width,
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PatternLessonScreen(
                                lesson: pattern,
                                onPractice:
                                    widget.canPractice?.call(pattern) ?? true
                                    ? widget.onPractice
                                    : null,
                              ),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pattern.category, style: noteLabel),
                              const SizedBox(height: 12),
                              Text(
                                pattern.title,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                pattern.cue,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: context.palette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (shown.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Text('No matching pattern. Try another term.'),
          ),
      ],
    );
  }
}

enum _LessonView { concept, code, dryRun }

enum _CodeMode { template, worked }

class PatternLessonScreen extends StatefulWidget {
  const PatternLessonScreen({super.key, required this.lesson, this.onPractice});
  final PatternLesson lesson;
  final ValueChanged<PatternLesson>? onPractice;

  @override
  State<PatternLessonScreen> createState() => _PatternLessonScreenState();
}

class _PatternLessonScreenState extends State<PatternLessonScreen>
    with SingleTickerProviderStateMixin {
  _LessonView _view = _LessonView.concept;
  CodeLanguage _language = CodeLanguage.python;
  _CodeMode _codeMode = _CodeMode.template;
  late final _player = DryRunPlayer(widget.lesson.dryRun(), this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _player.reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  void _setView(_LessonView view) {
    _player.pause();
    setState(() => _view = view);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.lesson.title)),
      bottomNavigationBar: _view == _LessonView.dryRun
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
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The dry run needs the room on a phone.
                    if (_view != _LessonView.dryRun) ...[
                      Text(
                        widget.lesson.cue,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Concept'),
                          selected: _view == _LessonView.concept,
                          onSelected: (_) => _setView(_LessonView.concept),
                        ),
                        ChoiceChip(
                          label: const Text('Code'),
                          selected: _view == _LessonView.code,
                          onSelected: (_) => _setView(_LessonView.code),
                        ),
                        ChoiceChip(
                          label: const Text('Dry run'),
                          selected: _view == _LessonView.dryRun,
                          onSelected: (_) => _setView(_LessonView.dryRun),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  key: ValueKey(_view),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                  children: [
                    AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      child: KeyedSubtree(
                        key: ValueKey(_view),
                        child: switch (_view) {
                          _LessonView.concept => _concept(context),
                          _LessonView.code => _code(context),
                          _LessonView.dryRun => _dryRun(context),
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (widget.onPractice != null &&
                        widget.lesson.problemSlug != null)
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          widget.onPractice!(widget.lesson);
                        },
                        icon: const Icon(Icons.arrow_forward),
                        label: const Text('Try a related problem'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _concept(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('The idea'),
      Text(
        widget.lesson.concept,
        style: const TextStyle(fontSize: 16, height: 1.65),
      ),
      const SizedBox(height: 14),
      OutlinedButton.icon(
        onPressed: () {
          _setView(_LessonView.dryRun);
          _player.start();
        },
        icon: const Icon(Icons.play_arrow_outlined),
        label: const Text('Watch it run'),
      ),
      const SizedBox(height: 20),
      _heading('How to recognize it'),
      Text(
        widget.lesson.recognize,
        style: const TextStyle(fontSize: 16, height: 1.65),
      ),
      const SizedBox(height: 20),
      _heading('When to use it'),
      Text(
        widget.lesson.whenToUse,
        style: const TextStyle(fontSize: 16, height: 1.65),
      ),
      const SizedBox(height: 20),
      _heading('In real software'),
      Text(
        widget.lesson.softwareUse,
        style: const TextStyle(fontSize: 16, height: 1.65),
      ),
      const SizedBox(height: 20),
      _heading('Watch for'),
      Text(
        widget.lesson.watchFor,
        style: const TextStyle(fontSize: 16, height: 1.65),
      ),
    ],
  );

  Widget _code(BuildContext context) {
    final code = _codeMode == _CodeMode.template
        ? patternTemplates[widget.lesson.title]![_language]!
        : widget.lesson.code[_language]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          _codeMode == _CodeMode.template ? 'Reusable template' : 'Worked code',
        ),
        Text(
          _codeMode == _CodeMode.template
              ? 'Adapt the input, decision, and return value to your problem.'
              : 'A complete example of this pattern on a small problem.',
          style: TextStyle(fontSize: 14, color: context.palette.muted),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Template'),
              selected: _codeMode == _CodeMode.template,
              onSelected: (_) => setState(() => _codeMode = _CodeMode.template),
            ),
            ChoiceChip(
              label: const Text('Worked code'),
              selected: _codeMode == _CodeMode.worked,
              onSelected: (_) => setState(() => _codeMode = _CodeMode.worked),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final language in CodeLanguage.values)
              ChoiceChip(
                label: Text(language.label),
                selected: _language == language,
                onSelected: (_) => setState(() => _language = language),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (context.mounted) {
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
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.palette.recess,
            borderRadius: BorderRadius.circular(12),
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

  Widget _dryRun(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        widget.lesson.example,
        style: const TextStyle(fontSize: 16, height: 1.5),
      ),
      const SizedBox(height: 12),
      DryRunView(
        player: _player,
        code: widget.lesson.code[CodeLanguage.python]!,
      ),
    ],
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    ),
  );
}
