import 'dart:math' as math;

import 'dry_run.dart';

// Each function runs its lesson's algorithm on the lesson's example and records
// what happens, so the picture cannot disagree with the code. The `code` parts
// are pieces of the lesson's Python; a test checks that each one is found.

DryRun hashMapRun() {
  const nums = [3, 8, 2, 7];
  const target = 9;
  final r = DryRun(272)
    ..text('goal', 'Find two numbers that add to $target', 170, 12)
    ..put(const Actor('map', '', 170, 240, w: 324, h: 52, look: Look.frame))
    ..text('mapName', 'seen: number → index', 170, 204)
    ..cells(nums, y: 52);
  r.step(
    'Four numbers and an empty map',
    'We read each number once. The map remembers the ones we have passed.',
    code: ['seen = {}'],
  );
  final seen = <int, int>{};
  for (final (i, value) in nums.indexed) {
    final need = target - value;
    if (i > 0) r.paint(['n${i - 1}'], Tone.plain);
    r
      ..change('n$i', tone: Tone.active)
      ..point('i', 'i', 'n$i', gap: 62)
      ..equation(
        ['$target', '−', '$value', '=', '$need'],
        from: {2: 'n$i'},
        y: 160,
      );
    r.step(
      'Look at $value',
      'Its partner must be $target − $value = $need. Have we already passed a $need?',
      code: ['need = target - value'],
      ms: 1300,
    );
    if (seen[need] case final int at) {
      r
        ..change('m$need', tone: Tone.good)
        ..change('n$at', tone: Tone.good);
      r.step(
        'Yes: $need is in the map',
        'One lookup finds it. The map also says where it was: index $at.',
        code: ['if need in seen'],
      );
      r
        ..equation(
          ['$need', '+', '$value', '=', '$target'],
          from: {0: 'm$need', 2: 'n$i'},
          y: 160,
        )
        ..change('n$i', tone: Tone.good);
      r.step(
        'Return [$at, $i]',
        'We never compared every pair. Each number needed just one lookup.',
        code: ['return [seen[need], i]'],
        ms: 1300,
      );
      return r;
    }
    seen[value] = i;
    r.put(
      Actor(
        'm$value',
        '$value → $i',
        56 + i * 76,
        240,
        w: 66,
        h: 34,
        from: 'n$i',
      ),
    );
    r.step(
      'No $need yet, so save $value',
      'Store $value with its index $i. A later number may need it.',
      code: ['if need in seen', 'seen[value] = i'],
    );
  }
  return r;
}

DryRun twoPointersRun() {
  const nums = [1, 3, 4, 7, 9];
  const target = 11;
  var left = 0, right = nums.length - 1;
  final r = DryRun(212)
    ..text('goal', 'Find a pair that adds to $target', 170, 12)
    ..cells(nums, y: 52, w: 48);
  void point() => r
    ..point('left', 'left', 'n$left', gap: 62)
    ..point('right', 'right', 'n$right', gap: 62)
    ..paint(['n$left', 'n$right'], Tone.active);
  point();
  r.step(
    'Start at both ends',
    'The numbers are sorted, so the smallest is on the left and the largest is on the right.',
    code: ['left, right = 0, len(nums) - 1'],
  );
  while (left < right) {
    final sum = nums[left] + nums[right];
    r.equation(
      ['${nums[left]}', '+', '${nums[right]}', '=', '$sum'],
      from: {0: 'n$left', 2: 'n$right'},
      y: 160,
    );
    if (sum == target) {
      r
        ..text(
          'verdict',
          'exactly $target',
          170,
          196,
          tone: Tone.good,
          size: 15,
          delay: .6,
        )
        ..paint(['n$left', 'n$right'], Tone.good);
      r.step(
        '${nums[left]} + ${nums[right]} = $target. Found it',
        'Return indices $left and $right. Most pairs were never checked.',
        code: ['if total == target'],
        ms: 1300,
      );
      return r;
    }
    final small = sum < target;
    r.text(
      'verdict',
      small ? 'too small' : 'too big',
      170,
      196,
      tone: Tone.active,
      size: 15,
      delay: .6,
    );
    r.step(
      '${nums[left]} + ${nums[right]} = $sum',
      'We need $target, so this is too ${small ? 'small. The left number must grow' : 'big. The right number must shrink'}.',
      code: ['total = nums[left] + nums[right]'],
      ms: 1300,
    );
    final out = small ? left : right;
    r
      ..remove('verdict')
      ..clearEquation()
      ..change('n$out', tone: Tone.faded);
    small ? left++ : right--;
    point();
    r.step(
      small ? 'Move left forward' : 'Move right back',
      small
          ? '${nums[out]} was too small even with the largest number left, so it is ruled out.'
          : '${nums[out]} was too big even with the smallest number left, so it is ruled out.',
      code: [small ? 'left += 1' : 'right -= 1'],
    );
  }
  return r;
}

DryRun slidingWindowRun() {
  const nums = [2, 1, 5, 1, 3, 2];
  const k = 3;
  final r = DryRun(216);
  r
    ..put(const Actor('window', '', 0, 0, look: Look.frame))
    ..cells(nums, y: 46, w: 44, gap: 9);
  void slide(int start) => r.put(
    Actor(
      'window',
      '',
      r.actor('n${start + 1}').x,
      46,
      w: 162,
      h: 54,
      look: Look.frame,
      tone: Tone.active,
    ),
  );
  slide(0);
  var sum = nums[0] + nums[1] + nums[2];
  var best = sum;
  r
    ..paint(['n0', 'n1', 'n2'], Tone.active)
    ..equation(
      ['2', '+', '1', '+', '5', '=', '$sum'],
      from: {0: 'n0', 2: 'n1', 4: 'n2'},
      y: 126,
    )
    ..text('bestName', 'best sum so far', 150, 186)
    ..put(
      Actor(
        'best',
        '$best',
        236,
        186,
        w: 44,
        h: 34,
        tone: Tone.good,
        delay: .6,
      ),
    );
  r.step(
    'Add up the first window',
    '2 + 1 + 5 = $sum. This is the only time we add every number in a window.',
    code: ['window = sum(nums[:k])', 'best = window'],
    ms: 1400,
  );
  for (var right = k; right < nums.length; right++) {
    final out = nums[right - k], into = nums[right], old = sum;
    final previous = r.result;
    sum += into - out;
    slide(right - k + 1);
    r
      ..change('n${right - k}', tone: Tone.faded)
      ..change('n$right', tone: Tone.active)
      ..equation(
        ['$old', '−', '$out', '+', '$into', '=', '$sum'],
        from: {0: previous, 2: 'n${right - k}', 4: 'n$right'},
        y: 126,
      );
    r.step(
      'Slide: drop $out, add $into',
      '$old − $out + $into = $sum. ${sum > best ? 'That beats $best.' : 'The best is still $best.'}',
      code: ['window += nums[right] - nums[right - k]'],
      ms: 1500,
    );
    if (sum > best) {
      best = sum;
      r.change('best', label: '$best');
      r.step(
        'New best: $best',
        'Remember the largest sum seen so far.',
        code: ['best = max(best, window)'],
      );
    }
  }
  r
    ..remove('window')
    ..paint([for (var i = 0; i < nums.length; i++) 'n$i'], Tone.faded)
    ..paint(['n2', 'n3', 'n4'], Tone.good)
    ..equation(
      ['$best', '÷', '$k', '=', '${best ~/ k}'],
      from: {0: 'best'},
      y: 126,
    );
  r.step(
    'Best average: ${best ~/ k}',
    'The window 5, 1, 3 adds to $best, and $best ÷ $k = ${best ~/ k}.',
    code: ['return best / k'],
    ms: 1300,
  );
  return r;
}

DryRun binarySearchRun() {
  const nums = [1, 3, 5, 7, 9, 11, 13, 15];
  const target = 9;
  var low = 0, high = nums.length - 1;
  final r = DryRun(206)
    ..text('goal', 'Find $target', 170, 10)
    ..cells(nums, y: 72, w: 36, gap: 5);
  _range(r, low, high);
  r.step(
    'The answer could be anywhere',
    'low and high mark the part still worth searching. Right now, that is all 8 numbers.',
    code: ['low, high = 0, len(nums) - 1'],
  );
  while (low <= high) {
    final mid = (low + high) ~/ 2;
    r
      ..point('mid', 'mid', 'n$mid', above: true, gap: 52)
      ..change('n$mid', tone: Tone.active)
      ..remove('verdict')
      ..equation(['$low', '+', '$high', '→ halfway =', '$mid'], y: 172);
    r.step(
      'Check the middle: ${nums[mid]}',
      low == high
          ? 'Only index $mid is left.'
          : 'Halfway between $low and $high is index $mid. It holds ${nums[mid]}.',
      code: ['mid = (low + high) // 2'],
    );
    r.clearEquation();
    if (nums[mid] == target) {
      r
        ..change('n$mid', tone: Tone.good)
        ..text(
          'verdict',
          '${nums[mid]} = $target',
          170,
          172,
          tone: Tone.good,
          size: 17,
        );
      r.step(
        'Found $target at index $mid',
        'Three checks were enough for 8 numbers. A million would take about 20.',
        code: ['if nums[mid] == target'],
      );
      return r;
    }
    final small = nums[mid] < target;
    final from = small ? low : mid, to = small ? mid : high;
    small ? low = mid + 1 : high = mid - 1;
    r
      ..paint([for (var i = from; i <= to; i++) 'n$i'], Tone.faded)
      ..text(
        'verdict',
        '${nums[mid]} is ${small ? 'less' : 'more'} than $target',
        170,
        172,
        tone: Tone.active,
        size: 15,
      );
    _range(r, low, high);
    r.step(
      small ? 'Too small: drop the left part' : 'Too big: drop the right part',
      small
          ? 'Everything up to ${nums[mid]} is too small as well, so low jumps to index $low.'
          : 'Everything from ${nums[mid]} up is too big as well, so high jumps to index $high.',
      code: [small ? 'low = mid + 1' : 'high = mid - 1'],
      ms: 1200,
    );
  }
  return r;
}

/// low and high share a cell at the end, so they lean apart.
void _range(DryRun r, int low, int high) {
  final lean = low == high ? 15.0 : 0.0;
  r
    ..point('low', 'low', 'n$low', shift: -lean, gap: 62)
    ..point('high', 'high', 'n$high', shift: lean, gap: 62);
}

DryRun graphRun() {
  const graph = {
    'A': ['B', 'C'],
    'B': ['D'],
    'C': ['E'],
    'D': <String>[],
    'E': <String>[],
  };
  const places = {
    'A': (170.0, 26.0),
    'B': (100.0, 86.0),
    'C': (240.0, 86.0),
    'D': (56.0, 150.0),
    'E': (284.0, 150.0),
  };
  final r = DryRun(284);
  _nodes(r, places);
  for (final MapEntry(key: node, value: next) in graph.entries) {
    for (final other in next) {
      r.link(Link('$node$other', node, other));
    }
  }
  r
    ..text('queueName', 'queue', 40, 212)
    ..text('orderName', 'visited', 40, 258)
    ..change('A', tone: Tone.active)
    ..put(const Actor('qA', 'A', 92, 212, w: 36, h: 34, from: 'A'));
  final queue = ['A'], seen = {'A'}, order = <String>[];
  void lineUp() {
    for (final (i, node) in queue.indexed) {
      r.change('q$node', x: 92 + i * 44);
    }
  }

  r.step(
    'Put A in the queue',
    'The queue holds places we have found but not visited yet.',
    code: ['queue = deque([start])'],
  );
  while (queue.isNotEmpty) {
    final node = queue.removeAt(0);
    order.add(node);
    r
      ..remove('q$node', to: 'o$node')
      ..put(
        Actor(
          'o$node',
          node,
          92 + (order.length - 1) * 44,
          258,
          w: 36,
          h: 34,
          tone: Tone.good,
          from: 'q$node',
        ),
      )
      ..change(node, tone: Tone.solid);
    lineUp();
    final found = graph[node]!.where((next) => !seen.contains(next)).toList();
    r.step(
      'Visit $node',
      found.isEmpty
          ? '$node was first in line. It leads nowhere new.'
          : 'Take $node from the front of the queue, then look at where it leads.',
      code: ['node = queue.popleft()', 'order.append(node)'],
    );
    if (found.isNotEmpty) {
      for (final next in found) {
        seen.add(next);
        queue.add(next);
        r
          ..change(next, tone: Tone.active)
          ..link(Link('$node$next', node, next, tone: Tone.active))
          ..put(Actor('q$next', next, 92, 212, w: 36, h: 34, from: next));
      }
      lineUp();
      r.step(
        '$node leads to ${found.join(' and ')}',
        '${found.length > 1 ? 'They join' : '$node’s neighbour joins'} the back of the queue, so closer places are always visited first.',
        code: ['seen.add(neighbor)', 'queue.append(neighbor)'],
        ms: 1200,
      );
    }
    r.change(node, tone: Tone.good);
  }
  r.step(
    'The queue is empty',
    'Visited ${order.join(', ')}: first A, then one step away, then two steps away.',
    code: ['return order'],
  );
  return r;
}

void _nodes(DryRun r, Map<String, (double, double)> places) {
  for (final MapEntry(key: name, value: (x, y)) in places.entries) {
    r.put(Actor(name, name, x, y, w: 42, h: 42, look: Look.round));
  }
}

DryRun stairsRun() {
  const n = 5;
  final r = DryRun(262);
  final ways = [1, 1];
  double x(int i) => 34 + i * 54.4;
  double y(int i) => 218 - i * 30;
  void stair(int i, {String? from}) => r
    ..put(
      Actor(
        's$i',
        '${ways[i]}',
        x(i),
        y(i),
        w: 48,
        h: 36,
        tone: i < 2 ? Tone.good : Tone.solid,
        from: from,
        delay: from == null ? 0 : .62,
      ),
    );
  for (var i = 0; i <= n; i++) {
    r.text('step$i', 'stair $i', x(i), y(i) + 28, size: 12);
  }
  r.text('goal', 'ways to reach each stair', 92, 14);
  stair(0);
  stair(1);
  r.step(
    'Two easy answers',
    'There is 1 way to be at the start, and 1 way to reach stair 1.',
    code: ['previous, current = 1, 1'],
  );
  for (var i = 2; i <= n; i++) {
    ways.add(ways[i - 1] + ways[i - 2]);
    if (i > 2) r.paint(['s${i - 3}', 's${i - 1}'], Tone.good);
    r
      ..change('s${i - 1}', tone: Tone.active)
      ..change('s${i - 2}', tone: Tone.active)
      ..equation(
        ['${ways[i - 2]}', '+', '${ways[i - 1]}', '=', '${ways[i]}'],
        from: {0: 's${i - 2}', 2: 's${i - 1}'},
        x: 96,
        y: 52,
      );
    stair(i, from: r.result);
    r.step(
      'Stair $i: ${ways[i - 2]} + ${ways[i - 1]} = ${ways[i]}',
      'The last move came from stair ${i - 1} or stair ${i - 2}, so add their two answers.',
      code: ['previous, current = current, previous + current'],
      ms: 1900,
    );
  }
  r
    ..clearEquation()
    ..paint([for (var i = 0; i <= n; i++) 's$i'], Tone.faded)
    ..change('s$n', tone: Tone.good);
  r.step(
    '${ways[n]} ways to reach stair $n',
    'Every answer was worked out once and used again. Nothing was counted twice.',
    code: ['return current'],
  );
  return r;
}

DryRun linkedListRun() {
  const names = ['null', '1', '2', '3', 'end'];
  final r = DryRun(152);
  for (final (i, name) in names.indexed) {
    final edge = i == 0 || i == 4;
    r.put(
      Actor(
        name,
        edge ? 'null' : name,
        32 + i * 69,
        76,
        w: 42,
        h: edge ? 26 : 42,
        look: edge ? Look.text : Look.round,
        tone: edge ? Tone.quiet : Tone.plain,
        size: edge ? 14 : 16,
      ),
    );
  }
  for (var i = 1; i <= 3; i++) {
    r.link(Link('next$i', names[i], names[i + 1], arrow: true));
  }
  r
    ..point('prev', 'prev', 'null', gap: 50)
    ..point('head', 'head', '1', gap: 50)
    ..change('1', tone: Tone.active);
  r.step(
    'Every arrow points right',
    'We walk along the list once and turn each arrow around.',
    code: ['prev = None'],
  );
  for (var i = 1; i <= 3; i++) {
    final node = names[i], next = names[i + 1], before = names[i - 1];
    final nextName = i == 3 ? 'null' : next;
    r.point('nxt', 'nxt', next, above: true, gap: 58);
    r.step(
      'Remember what comes after $node',
      i == 3
          ? '3 is the last node, so nothing comes after it.'
          : 'Save $next in nxt. Otherwise, turning the arrow would lose the rest of the list.',
      code: ['nxt = head.next'],
    );
    r.link(Link('next$i', node, before, arrow: true, tone: Tone.good));
    r.step(
      'Turn the arrow around',
      '$node now points back to $before.',
      code: ['head.next = prev'],
      ms: 1500,
    );
    r
      ..change(node, tone: Tone.good)
      ..point('prev', 'prev', node, gap: 50)
      ..point('head', 'head', next, gap: 50)
      ..remove('nxt');
    if (i < 3) r.change(next, tone: Tone.active);
    r.step(
      'Step forward',
      'prev moves to $node and head moves to $nextName.',
      code: ['prev, head = head, nxt'],
    );
  }
  r
    ..remove('head')
    ..change('end', tone: Tone.faded);
  r.step(
    'The list is reversed',
    'head ran off the end, so prev is the new front: 3 → 2 → 1 → null.',
    code: ['return prev'],
  );
  return r;
}

DryRun stackRun() {
  const temps = [73, 74, 71, 76];
  final r = DryRun(280)
    ..cells(temps, y: 28, w: 52, below: (i) => 'day $i')
    ..text('waitName', 'days until warmer', 170, 134)
    ..text('stackName', 'stack: days still waiting', 88, 270);
  for (var i = 0; i < temps.length; i++) {
    r.put(Actor('w$i', '·', r.actor('n$i').x, 102, w: 52, h: 34));
  }
  r.step(
    'How long until a warmer day?',
    'A day waits on the stack until a warmer one arrives.',
    code: ['stack = []'],
  );
  final stack = <int>[];
  for (final (i, temp) in temps.indexed) {
    if (i > 0) r.change('n${i - 1}', tone: Tone.plain);
    r.change('n$i', tone: Tone.active);
    while (stack.isNotEmpty && temps[stack.last] < temp) {
      final j = stack.removeLast();
      r
        ..equation(['$i', '−', '$j', '=', '${i - j}'], y: 196, x: 254)
        ..remove('s$j', to: 'w$j')
        ..change('w$j', label: '${i - j}', tone: Tone.good);
      r.step(
        '$temp is warmer than ${temps[j]}',
        'Day $j stops waiting. It waited from day $j to day $i: ${i - j} ${i - j == 1 ? 'day' : 'days'}.',
        code: ['j = stack.pop()', 'answer[j] = i - j'],
        ms: 1500,
      );
    }
    final under = stack.isEmpty ? null : temps[stack.last];
    stack.add(i);
    r
      ..clearEquation()
      ..put(
        Actor(
          's$i',
          '$temp°',
          88,
          240 - (stack.length - 1) * 38,
          w: 96,
          h: 34,
          tone: Tone.active,
          from: 'n$i',
        ),
      );
    r.step(
      'Day $i starts waiting',
      under == null
          ? 'Nothing else is on the stack. Put $temp° on it.'
          : '$temp is not warmer than $under, so $temp° goes on top and both wait.',
      code: ['stack.append(i)'],
      ms: 1200,
    );
  }
  r
    ..change('n3', tone: Tone.plain)
    ..change('s3', tone: Tone.faded)
    ..change('w3', label: '0', tone: Tone.good);
  r.step(
    'No warmer day for ${temps.last}',
    'It never left the stack, so its answer stays 0. Result: [1, 2, 1, 0].',
    code: ['return answer'],
  );
  return r;
}

DryRun treeRun() {
  const children = {
    '3': ['9', '20'],
    '20': ['15', '7'],
  };
  const places = {
    '3': (170.0, 26.0),
    '9': (90.0, 98.0),
    '20': (250.0, 98.0),
    '15': (200.0, 176.0),
    '7': (300.0, 176.0),
  };
  final r = DryRun(284);
  _nodes(r, places);
  for (final MapEntry(key: node, value: next) in children.entries) {
    for (final child in next) {
      r.link(Link('$node$child', node, child));
    }
  }
  r.step(
    'How deep is this tree?',
    'Each node asks its children the same question, then adds 1 for itself.',
  );
  int depth(String node) {
    final (x, y) = places[node]!;
    r.change(node, tone: Tone.active);
    final below = children[node] ?? const <String>[];
    if (below.isEmpty) {
      r
        ..clearEquation()
        ..change(node, tone: Tone.good)
        ..put(
          Actor(
            'd$node',
            'depth 1',
            x,
            y + 37,
            w: 62,
            h: 26,
            size: 13,
            tone: Tone.solid,
            from: node,
          ),
        );
      r.step(
        '$node answers 1',
        'It has no children, so 1 + max(0, 0) = 1.',
        code: ['if node is None: return 0', 'return 1 + max('],
      );
      return 1;
    }
    r.clearEquation();
    for (final child in below) {
      r.link(Link('$node$child', node, child, tone: Tone.active));
    }
    r.step(
      '$node asks its children',
      '“How deep are you?” $node cannot answer until ${below.join(' and ')} do.',
      code: ['return 1 + max('],
    );
    final answers = [for (final child in below) depth(child)];
    final total = 1 + answers.reduce(math.max);
    r.equation(
      ['1', '+ max(', '${answers[0]}', ',', '${answers[1]}', ') =', '$total'],
      from: {2: 'd${below[0]}', 4: 'd${below[1]}'},
      y: 258,
    );
    for (final child in below) {
      r
        ..remove('d$child')
        ..link(Link('$node$child', node, child, tone: Tone.good));
    }
    r
      ..change(node, tone: Tone.good)
      ..put(
        Actor(
          'd$node',
          'depth $total',
          x + (node == '3' ? 62 : 56),
          y,
          w: 62,
          h: 26,
          size: 13,
          tone: Tone.solid,
          from: r.result,
          delay: .65,
        ),
      );
    r.step(
      '$node answers $total',
      'Keep the larger answer, ${total - 1}, and add 1 for $node itself.',
      code: ['return 1 + max('],
      ms: 2000,
    );
    return total;
  }

  final answer = depth('3');
  r
    ..clearEquation()
    ..text(
      'done',
      'the tree is $answer levels deep',
      170,
      258,
      tone: Tone.good,
      size: 16,
    );
  r.step(
    'The tree is $answer levels deep',
    'Questions travelled down, and answers came back up. Every node answered once.',
  );
  return r;
}

DryRun trieRun() {
  const places = {
    'c': (170.0, 122.0),
    'ca': (170.0, 180.0),
    'cat': (112.0, 238.0),
    'car': (228.0, 238.0),
  };
  final r = DryRun(268)
    ..put(
      const Actor(
        'root',
        'root',
        170,
        66,
        w: 56,
        h: 30,
        size: 13,
        tone: Tone.good,
      ),
    );
  void word(String text) {
    for (var i = 0; i < 3; i++) {
      r.put(Actor('$text$i', text[i], 126 + i * 44, 18, w: 36, h: 32));
    }
  }

  word('cat');
  r.step(
    'Insert “cat”',
    'Each letter becomes one step down from the root.',
    code: ['node = root'],
  );
  final made = {'root'};
  for (final text in ['cat', 'car']) {
    if (text == 'car') {
      for (var i = 0; i < 3; i++) {
        r.remove('cat$i');
      }
      r.paint(['c', 'ca', 'cat'], Tone.plain);
      word(text);
      r.step(
        'Now insert “car”',
        'Start at the root again and follow the letters that already exist.',
        code: ['node = root'],
      );
    }
    var at = 'root';
    for (var i = 0; i < 3; i++) {
      final next = text.substring(0, i + 1);
      final letter = text[i];
      final (x, y) = places[next]!;
      if (i > 0) r.change('$text${i - 1}', tone: Tone.faded);
      r.change('$text$i', tone: Tone.active);
      if (made.add(next)) {
        r
          ..put(
            Actor(
              next,
              letter,
              x,
              y,
              w: 40,
              h: 40,
              look: Look.round,
              tone: Tone.active,
              from: '$text$i',
            ),
          )
          ..link(Link('to$next', at, next));
        r.step(
          'Add $letter',
          i == 0
              ? 'The root has no $letter yet, so make one.'
              : 'There is no $letter below ${at[at.length - 1]} yet, so make one.',
          code: ['node = node.setdefault(ch, {})'],
          ms: 1200,
        );
      } else {
        r
          ..change(next, tone: Tone.active)
          ..link(Link('to$next', at, next, tone: Tone.active));
        r.step(
          '$letter is already there',
          'Reuse it. Both words share this part of the path.',
          code: ['node = node.setdefault(ch, {})'],
        );
      }
      at = next;
    }
    r.change(text, label: '${text[2]} ✓', tone: Tone.good);
    r.step(
      'Mark the end of “$text”',
      'The tick means a whole word finishes here.',
      code: ['node["#"] = True'],
    );
  }
  for (final id in ['cat', 'car']) {
    r.change(id, tone: Tone.good);
  }
  r.paint(['c', 'ca'], Tone.active);
  r.step(
    '“ca” is only a prefix',
    'We can walk to it, but it has no tick, so it is not a saved word.',
    code: ['return "#" in node'],
  );
  return r;
}

DryRun backtrackingRun() {
  const nums = [1, 2, 3];
  const places = {
    '': (170.0, 40.0),
    '1': (92.0, 102.0),
    '2': (212.0, 102.0),
    '3': (294.0, 102.0),
    '1,2': (52.0, 164.0),
    '1,3': (128.0, 164.0),
    '2,3': (212.0, 164.0),
    '1,2,3': (52.0, 226.0),
  };
  final r = DryRun(292)..text('pathName', 'path', 116, 270);
  final path = <int>[], undone = <int>[];
  var answers = 0;
  String key() => path.join(',');
  void record({String? parent}) {
    answers++;
    final id = key();
    final (x, y) = places[id]!;
    if (parent != null) r.change('p$parent', tone: Tone.good);
    r
      ..put(
        Actor(
          'p$id',
          id.isEmpty ? '∅' : id,
          x,
          y,
          w: 58,
          h: 36,
          size: 15,
          tone: Tone.solid,
          from: parent == null ? null : 'p$parent',
        ),
      )
      ..text('count', 'subsets found: $answers', 170, 8);
    if (parent != null) r.link(Link('l$id', 'p$parent', 'p$id'));
  }

  record();
  r.step(
    'Start with nothing chosen',
    'The empty set ∅ is a subset too, so record it.',
    code: ['out.append(path.copy())'],
  );
  void explore(int start) {
    for (var i = start; i < nums.length; i++) {
      final parent = key();
      if (undone.isNotEmpty) {
        for (final value in undone) {
          r.remove('c$value');
        }
        r.change('p$parent', tone: Tone.solid);
        r.step(
          'Undo ${undone.join(', then ')}',
          'That branch is finished. Go back to ${parent.isEmpty ? 'the empty set' : '[$parent]'} and try the next number.',
          code: ['path.pop()'],
        );
        undone.clear();
      }
      final value = nums[i];
      path.add(value);
      record(parent: parent);
      r.put(
        Actor(
          'c$value',
          '$value',
          160 + (path.length - 1) * 44,
          270,
          w: 36,
          h: 34,
          tone: Tone.active,
        ),
      );
      r.step(
        'Choose $value',
        'The path is now [${path.join(', ')}]. Record it.${value == 3 ? ' No numbers are left after 3.' : ''}',
        code: ['path.append(nums[i])', 'out.append(path.copy())'],
        ms: 1100,
      );
      explore(i + 1);
      r.change('p${key()}', tone: Tone.good);
      path.removeLast();
      undone.add(value);
    }
  }

  explore(0);
  r
    ..remove('c3')
    ..change('p3', tone: Tone.good);
  r.step(
    'All $answers subsets found',
    'Choose, explore, undo. The same three moves covered every combination once.',
    code: ['return out'],
  );
  return r;
}

DryRun heapRun() {
  const nums = [3, 1, 5, 2, 6];
  const k = 3;
  const slots = [(170.0, 128.0), (106.0, 196.0), (234.0, 196.0), (62.0, 262.0)];
  final r = DryRun(290)
    ..cells(nums, y: 28, w: 42)
    ..text('goal', 'min-heap: smallest on top, keep $k', 170, 90);
  for (final (i, (x, y)) in slots.indexed) {
    r.put(
      Actor('s$i', '', x, y, w: 42, h: 42, look: Look.round, tone: Tone.ghost),
    );
  }
  final heap = <int>[];
  void arrange() {
    for (final (i, value) in heap.indexed) {
      r.change('h$value', x: slots[i].$1, y: slots[i].$2);
    }
    for (var i = 1; i < slots.length; i++) {
      if (i < heap.length) {
        r.link(Link('e$i', 's${(i - 1) ~/ 2}', 's$i'));
      } else {
        r.unlink('e$i');
      }
    }
  }

  void swap(int a, int b) {
    final value = heap[a];
    heap[a] = heap[b];
    heap[b] = value;
    arrange();
  }

  const push = 'heapq.heappush(heap, value)', pop = 'heapq.heappop(heap)';
  r.step(
    'Keep only the $k largest numbers',
    'We want the 3rd largest. In a heap of $k, it will be the one on top.',
    code: ['heap = []'],
  );
  for (final (i, value) in nums.indexed) {
    if (i > 0) r.change('n${i - 1}', tone: Tone.faded);
    for (final other in heap) {
      r.change('h$other', tone: Tone.plain);
    }
    heap.add(value);
    r
      ..change('n$i', tone: Tone.active)
      ..put(
        Actor(
          'h$value',
          '$value',
          0,
          0,
          w: 42,
          h: 42,
          look: Look.round,
          tone: Tone.active,
          from: 'n$i',
        ),
      );
    arrange();
    var at = heap.length - 1;
    final parent = at == 0 ? null : heap[(at - 1) ~/ 2];
    r.step(
      'Add $value',
      parent == null
          ? 'The heap is empty, so $value goes on top.'
          : value < parent
          ? 'It lands at the bottom, but $value is smaller than $parent above it.'
          : '$value is not smaller than $parent above it, so it can stay there.',
      code: [push],
      ms: 1200,
    );
    while (at > 0 && heap[at] < heap[(at - 1) ~/ 2]) {
      final above = heap[(at - 1) ~/ 2];
      swap(at, (at - 1) ~/ 2);
      at = (at - 1) ~/ 2;
      r.step(
        'Swap $value and $above',
        'Smaller numbers move up, so the smallest always ends on top.',
        code: [push],
        ms: 1200,
      );
    }
    if (heap.length <= k) continue;
    final smallest = heap.first, moved = heap.removeLast();
    heap[0] = moved;
    r
      ..remove('h$smallest')
      ..paint([for (final other in heap) 'h$other'], Tone.plain)
      ..change('h$moved', tone: Tone.active);
    arrange();
    r.step(
      'Too many: remove $smallest',
      '$k others are larger, so $smallest cannot be the answer. $moved fills the gap on top.',
      code: [pop],
      ms: 1300,
    );
    at = 0;
    while (true) {
      var least = at;
      for (final child in [2 * at + 1, 2 * at + 2]) {
        if (child < heap.length && heap[child] < heap[least]) least = child;
      }
      if (least == at) break;
      final below = heap[least];
      swap(at, least);
      at = least;
      r.step(
        'Swap $moved and $below',
        '$below is smaller, so it moves up to the top.',
        code: [pop],
        ms: 1200,
      );
    }
  }
  r
    ..paint([for (var i = 0; i < nums.length; i++) 'n$i'], Tone.faded)
    ..paint([for (final value in heap) 'h$value'], Tone.plain)
    ..change('h${heap.first}', tone: Tone.good);
  r.step(
    'The 3rd largest is ${heap.first}',
    'The heap holds the $k largest numbers, and the smallest of those is on top.',
    code: ['return heap[0]'],
  );
  return r;
}

DryRun topologicalRun() {
  const graph = {
    'A': ['B', 'C'],
    'B': ['D'],
    'C': ['D'],
    'D': <String>[],
  };
  const places = {
    'A': (170.0, 26.0),
    'B': (104.0, 94.0),
    'C': (236.0, 94.0),
    'D': (170.0, 162.0),
  };
  final r = DryRun(284);
  _nodes(r, places);
  final waiting = {for (final task in graph.keys) task: 0};
  for (final MapEntry(key: task, value: next) in graph.entries) {
    for (final other in next) {
      waiting[other] = waiting[other]! + 1;
      r.link(Link('$task$other', task, other, arrow: true));
    }
  }
  for (final MapEntry(key: task, value: (x, y)) in places.entries) {
    r.put(
      Actor(
        'w$task',
        'waits: ${waiting[task]}',
        x + (task == 'B' ? -58 : 58),
        y,
        w: 62,
        h: 26,
        size: 12,
      ),
    );
  }
  r
    ..text('readyName', 'ready', 40, 212)
    ..text('doneName', 'done', 40, 258);
  r.step(
    'Arrows show what comes first',
    'A must finish before B and C. D waits for both B and C.',
    code: ['degree[after] += 1'],
  );
  final queue = <String>[], done = <String>[];
  void ready(String task) {
    queue.add(task);
    r
      ..change('w$task', tone: Tone.good)
      ..change(task, tone: Tone.active)
      ..put(
        Actor(
          'q$task',
          task,
          92 + (queue.length - 1) * 44,
          212,
          w: 36,
          h: 34,
          tone: Tone.active,
          from: task,
          delay: .3,
        ),
      );
  }

  ready('A');
  r.step(
    'A is ready',
    'A waits for nothing, so it can go first.',
    code: ['queue = deque('],
  );
  while (queue.isNotEmpty) {
    final task = queue.removeAt(0);
    done.add(task);
    r
      ..remove('q$task', to: 'o$task')
      ..remove('w$task')
      ..change(task, tone: Tone.good)
      ..put(
        Actor(
          'o$task',
          task,
          92 + (done.length - 1) * 44,
          258,
          w: 36,
          h: 34,
          tone: Tone.good,
          from: 'q$task',
        ),
      );
    for (final (i, other) in queue.indexed) {
      r.change('q$other', x: 92 + i * 44);
    }
    final next = graph[task]!;
    r.step(
      'Finish $task',
      next.isEmpty
          ? 'Nothing was waiting for $task.'
          : '${next.join(' and ')} no longer ${next.length > 1 ? 'have' : 'has'} to wait for it.',
      code: ['node = queue.popleft()'],
    );
    if (next.isEmpty) continue;
    final unlocked = <String>[];
    for (final other in next) {
      waiting[other] = waiting[other]! - 1;
      r
        ..unlink('$task$other')
        ..change('w$other', label: 'waits: ${waiting[other]}');
      if (waiting[other] == 0) {
        unlocked.add(other);
        ready(other);
      }
    }
    r.step(
      unlocked.isEmpty
          ? '${next.single} still waits for ${waiting[next.single]}'
          : '${unlocked.join(' and ')} ${unlocked.length > 1 ? 'are' : 'is'} ready',
      unlocked.isEmpty
          ? 'One arrow into ${next.single} is gone, but another is left.'
          : 'No arrows are left pointing in, so ${unlocked.length > 1 ? 'they join' : 'it joins'} the ready line.',
      code: ['degree[nxt] -= 1', 'if degree[nxt] == 0'],
      ms: 1300,
    );
  }
  r.step(
    'All ${done.length} tasks finished',
    'Order: ${done.join(', ')}. If tasks had waited on each other in a circle, some would never be ready.',
    code: ['return done == n'],
  );
  return r;
}

DryRun gridRun() {
  final r = DryRun(254);
  final ways = List.generate(3, (_) => List.filled(3, 1));
  String id(int row, int col) => 'g$row$col';
  for (var row = 0; row < 3; row++) {
    for (var col = 0; col < 3; col++) {
      final edge = row == 0 || col == 0;
      r.put(
        Actor(
          id(row, col),
          edge ? '1' : '',
          104 + col * 66,
          32 + row * 60,
          w: 56,
          h: 50,
          size: 18,
          tone: edge ? Tone.good : Tone.plain,
        ),
      );
    }
  }
  r.step(
    'The edges are easy',
    'You can only move right or down, so there is 1 way to reach any cell on the top or left edge.',
    code: ['dp = [[1] * cols for _ in range(rows)]'],
  );
  for (var row = 1; row < 3; row++) {
    for (var col = 1; col < 3; col++) {
      final above = ways[row - 1][col], left = ways[row][col - 1];
      final total = ways[row][col] = above + left;
      for (var a = 0; a < 3; a++) {
        for (var b = 0; b < 3; b++) {
          if (r.actor(id(a, b)).label.isNotEmpty) {
            r.change(id(a, b), tone: Tone.good);
          }
        }
      }
      r
        ..paint([id(row - 1, col), id(row, col - 1)], Tone.active)
        ..equation(
          ['$above', '+', '$left', '=', '$total'],
          from: {0: id(row - 1, col), 2: id(row, col - 1)},
          y: 226,
        );
      r.step(
        '$above + $left = $total',
        'Add the cell above and the cell to the left. Every path in comes through one of those two.',
        code: ['dp[r][c] = dp[r-1][c] + dp[r][c-1]'],
        ms: 1400,
      );
      final sum = r.result;
      final finished = row == 2 && col == 2;
      r
        ..clearEquation()
        ..put(
          Actor(
            'fly',
            '$total',
            r.actor(id(row, col)).x,
            r.actor(id(row, col)).y,
            w: 56,
            h: 50,
            size: 18,
            tone: finished ? Tone.good : Tone.solid,
            from: sum,
          ),
        );
      r.step(
        finished ? '$total ways to reach the end' : 'Write $total in the cell',
        finished
            ? 'The last cell is the answer. Each cell was worked out once.'
            : 'The next cells will use this answer.',
        code: [
          finished ? 'return dp[-1][-1]' : 'dp[r][c] = dp[r-1][c] + dp[r][c-1]',
        ],
      );
      r
        ..remove('fly', to: id(row, col))
        ..change(id(row, col), label: '$total');
    }
  }
  return r;
}

DryRun greedyRun() {
  const nums = [2, 3, 1, 1, 4];
  final last = nums.length - 1;
  final r = DryRun(224)..cells(nums, y: 64, w: 48);
  var farthest = 0;
  void reach(int to) {
    final start = r.actor('n0').x - 24, end = r.actor('n$to').x + 24;
    r
      ..put(
        Actor(
          'reach',
          '',
          (start + end) / 2,
          122,
          w: end - start,
          h: 10,
          tone: Tone.solid,
        ),
      )
      ..text(
        'reachName',
        'can reach index $to',
        (start + end) / 2 < 80 ? 80 : (start + end) / 2,
        142,
        tone: Tone.active,
      );
  }

  reach(0);
  r
    ..point('i', 'i', 'n0', above: true, gap: 52)
    ..change('n0', tone: Tone.active);
  r.step(
    'Each number is the longest jump from there',
    'The blue bar shows how far we can get. At first, that is only index 0.',
    code: ['farthest = 0'],
  );
  for (var i = 0; i < 3; i++) {
    final to = i + nums[i];
    final further = to > farthest;
    if (i > 0) r.change('n${i - 1}', tone: Tone.good);
    r
      ..point('i', 'i', 'n$i', above: true, gap: 52)
      ..change('n$i', tone: Tone.active)
      ..equation(
        ['$i', '+', '${nums[i]}', '=', '$to'],
        from: {0: 'x$i', 2: 'n$i'},
        y: 192,
      );
    r.step(
      'From index $i, jump up to ${nums[i]}',
      '$i + ${nums[i]} = $to. ${further ? 'That is further than index $farthest.' : 'We can already reach index $farthest, so nothing changes.'}',
      code: [
        'if i > farthest: return False',
        'farthest = max(farthest, i + jump)',
      ],
      ms: 1400,
    );
    if (further) {
      farthest = to;
      reach(to);
      r.step(
        'The bar grows to index $to',
        to >= last
            ? 'It now covers the last index.'
            : 'Every index under the bar can be reached.',
        code: ['farthest = max(farthest, i + jump)'],
        ms: 1200,
      );
    }
  }
  r
    ..clearEquation()
    ..remove('i')
    ..paint([for (var i = 0; i <= last; i++) 'n$i'], Tone.good);
  r.step(
    'Yes, the end can be reached',
    'Indices 3 and 4 are under the bar too, so the loop finishes. We never had to pick the exact jumps.',
    code: ['return True'],
  );
  return r;
}

DryRun intervalsRun() {
  final items = [(8, 10), (1, 3), (2, 6)];
  final r = DryRun(252);
  double at(num value) => 30 + value * 28;
  double middle((int, int) item) => at((item.$1 + item.$2) / 2);
  double wide((int, int) item) => (item.$2 - item.$1) * 28;
  String name((int, int) item) => 'b${item.$1}';
  for (final (row, item) in items.indexed) {
    r.put(
      Actor(
        name(item),
        '${item.$1}–${item.$2}',
        middle(item),
        24 + row * 40,
        w: wide(item),
        h: 30,
        size: 14,
      ),
    );
  }
  for (var value = 0; value <= 10; value++) {
    r.text('t$value', '$value', at(value), 240, size: 12);
  }
  r
    ..put(const Actor('lane', '', 170, 196, w: 324, h: 48, look: Look.frame))
    ..text('laneName', 'merged', 170, 158);
  r.step(
    'Three ranges, in any order',
    'We want one set of ranges with no overlaps.',
    code: ['out = []'],
  );
  items.sort((a, b) => a.$1.compareTo(b.$1));
  for (final (row, item) in items.indexed) {
    r.change(name(item), y: 24 + row * 40);
  }
  r.step(
    'Sort by where they start',
    'Now any range that overlaps must be next to the one it overlaps.',
    code: ['intervals.sort()'],
    ms: 1300,
  );
  final out = <(int, int)>[];
  for (final item in items) {
    final (start, end) = item;
    r.change(name(item), tone: Tone.active);
    if (out.isEmpty) {
      r.put(
        Actor(
          'm0',
          '$start–$end',
          middle(item),
          196,
          w: wide(item),
          h: 30,
          size: 14,
          tone: Tone.good,
          from: name(item),
        ),
      );
      out.add(item);
      r.step(
        'Copy the first range down',
        'There is nothing to overlap with yet.',
        code: ['else: out.append([start, end])'],
      );
    } else {
      final (openStart, openEnd) = out.last;
      final open = 'm${out.length - 1}';
      final overlaps = start <= openEnd;
      r.change(open, tone: overlaps ? Tone.active : Tone.good);
      r.step(
        'Does $start–$end touch $openStart–$openEnd?',
        overlaps
            ? 'Yes. It starts at $start, before $openEnd is over.'
            : 'No. It starts at $start, after $openEnd is over.',
        code: ['if out and start <= out[-1][1]'],
      );
      if (overlaps) {
        final merged = (openStart, math.max(openEnd, end));
        out.last = merged;
        r
          ..change(
            open,
            label: '${merged.$1}–${merged.$2}',
            x: middle(merged),
            w: wide(merged),
            tone: Tone.good,
          )
          ..change(name(item), tone: Tone.faded);
        r.step(
          'Stretch it to ${merged.$2}',
          'The two ranges become one: ${merged.$1}–${merged.$2}.',
          code: ['out[-1][1] = max(out[-1][1], end)'],
          ms: 1300,
        );
      } else {
        r.put(
          Actor(
            'm${out.length}',
            '$start–$end',
            middle(item),
            196,
            w: wide(item),
            h: 30,
            size: 14,
            tone: Tone.good,
            from: name(item),
          ),
        );
        out.add(item);
        r.step(
          'There is a gap, so start a new range',
          '$start–$end goes in on its own.',
          code: ['else: out.append([start, end])'],
        );
      }
    }
    r.change(name(item), tone: Tone.faded);
  }
  r.step(
    'Two ranges are left',
    'Result: ${out.map((item) => '[${item.$1}, ${item.$2}]').join(' and ')}. One pass was enough after sorting.',
    code: ['return out'],
  );
  return r;
}

DryRun xorRun() {
  const nums = [4, 1, 4, 2, 1];
  const code = ['for value in nums: answer ^= value'];
  final r = DryRun(252);
  double column(int bit) => 144 + bit * 50;
  bool on(int value, int bit) => value & (4 >> bit) != 0;
  r
    ..cells(nums, y: 26, w: 42)
    ..text('answerName', 'answer', 66, 206)
    ..text('answerValue', '= 0', 304, 206, tone: Tone.plain, size: 16);
  for (var bit = 0; bit < 3; bit++) {
    r
      ..text('head$bit', '${4 >> bit}s', column(bit), 100, size: 12)
      ..put(Actor('a$bit', '0', column(bit), 206, h: 42));
  }
  var answer = 0;
  r.step(
    'Start with 0',
    'Each number is three on/off bits, worth 4, 2 and 1. We flip bits as numbers arrive.',
    code: ['answer = 0'],
  );
  for (final (i, value) in nums.indexed) {
    final again = nums.take(i).contains(value);
    if (i > 0) r.change('n${i - 1}', tone: Tone.faded);
    r
      ..change('n$i', tone: Tone.active)
      ..text('valueName', '$value is', 66, 140, tone: Tone.active, size: 15);
    for (var bit = 0; bit < 3; bit++) {
      final flips = on(value, bit);
      r
        ..change('a$bit', tone: Tone.plain)
        ..put(
          Actor(
            'v$i$bit',
            flips ? '1' : '0',
            column(bit),
            140,
            h: 42,
            tone: flips ? Tone.active : Tone.faded,
            from: 'n$i',
          ),
        );
    }
    final flipped = [
      for (var bit = 0; bit < 3; bit++)
        if (on(value, bit)) '${4 >> bit}s',
    ].join(' and ');
    r.step(
      'Bring in $value',
      'Its $flipped bit is on, so that is the bit to flip.',
      code: code,
      ms: 1200,
    );
    final before = answer;
    answer ^= value;
    for (var bit = 0; bit < 3; bit++) {
      r.remove('v$i$bit', to: on(value, bit) ? 'a$bit' : null);
      if (on(value, bit)) {
        r.change(
          'a$bit',
          label: on(answer, bit) ? '1' : '0',
          tone: Tone.active,
        );
      }
    }
    r
      ..remove('valueName')
      ..change('answerValue', label: '= $answer');
    r.step(
      again ? 'The second $value cancels the first' : 'Flip the $flipped bit',
      again
          ? 'Flipping the same bit twice puts it back. The answer goes from $before to $answer.'
          : 'The answer goes from $before to $answer.',
      code: code,
      ms: 1200,
    );
  }
  r.paint([for (var i = 0; i < nums.length; i++) 'n$i'], Tone.faded);
  r.paint(['a0', 'a1', 'a2', 'n${nums.indexOf(answer)}'], Tone.good);
  r.step(
    '$answer is the number without a pair',
    'Both 4s and both 1s cancelled out, so only $answer is left.',
    code: ['return answer'],
  );
  return r;
}

DryRun squareRootRun() {
  const x = 10;
  var low = 0, high = x, best = 0;
  final r = DryRun(244)
    ..text('goal', 'Largest number whose square is at most $x', 170, 10)
    ..cells(
      [for (var i = 0; i <= x; i++) i],
      y: 72,
      w: 25,
      gap: 5,
      size: 14,
      below: (_) => '',
    )
    ..text('bestName', 'best so far', 140, 222)
    ..put(const Actor('best', '0', 206, 222, w: 42, h: 34, tone: Tone.good));
  _range(r, low, high);
  r.step(
    'The answer is between 0 and $x',
    'Squares only grow, so we can cut the choices in half each time.',
    code: ['low, high, best = 0, x, 0'],
  );
  while (low <= high) {
    final mid = (low + high) ~/ 2, square = mid * mid;
    final fits = square <= x;
    r
      ..point('mid', 'mid', 'n$mid', above: true, gap: 52)
      ..change('n$mid', tone: Tone.active)
      ..equation(
        ['$mid', '×', '$mid', '=', '$square'],
        from: {0: 'n$mid', 2: 'n$mid'},
        y: 174,
      );
    r.step(
      'Try $mid',
      '$mid × $mid = $square, which is ${fits ? 'not more than $x. It fits' : 'more than $x. Too big'}.',
      code: ['mid = (low + high) // 2', 'if mid * mid <= x'],
      ms: 1300,
    );
    final from = fits ? low : mid, to = fits ? mid : high;
    r.paint([for (var i = from; i <= to; i++) 'n$i'], Tone.faded);
    if (fits) {
      if (r.has('n$best')) r.change('n$best', tone: Tone.faded);
      best = mid;
      low = mid + 1;
      r
        ..change('n$mid', tone: Tone.good)
        ..change('best', label: '$best');
    } else {
      high = mid - 1;
    }
    _range(r, low, math.max(high, 0));
    r.step(
      fits ? '$mid works. Look for something larger' : 'Drop $mid and above',
      fits
          ? 'Remember $mid as the best so far, and move low to $low.'
          : 'Larger numbers have larger squares, so high moves to $high.',
      code: [fits ? 'best = mid; low = mid + 1' : 'high = mid - 1'],
      ms: 1200,
    );
  }
  r
    ..clearEquation()
    ..remove('mid')
    ..remove('low')
    ..remove('high');
  r.step(
    'The answer is $best',
    'low passed high, so nothing is left to try. $best × $best = ${best * best} fits, and ${best + 1} × ${best + 1} = ${(best + 1) * (best + 1)} does not.',
    code: ['return best'],
  );
  return r;
}
