import '../patterns/dry_run.dart';
import 'course_stage.dart';

// One scene per database lesson. They illustrate the lesson's example on a few
// sample rows; they do not run SQL. The `code` parts point at lines of the
// lesson's SQL, and a test checks that each one is found.

DryRun relationalModelScene() {
  final r = DryRun(132);
  final users = Sheet(
    r,
    'u',
    'users',
    ['email', 'id'],
    [122, 30],
    left: 4,
    top: 14,
  );
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['user_id', 'id', 'status'],
    [54, 36, 50],
    left: 188,
    top: 14,
  );
  users.add(['ada@example.com', '7'], tone: Tone.active);
  r.step(
    'One table for people',
    'Ada gets a row in users. The key 7 will always mean Ada.',
    code: ['CREATE TABLE users (', 'id INTEGER PRIMARY KEY, email'],
  );
  users.tone(0, Tone.plain, [0]);
  orders.add(['7', '41', 'paid'], from: ['u.0.1', null, null]);
  orders.tone(0, Tone.active, [0]);
  r.link(const Link('l1', 'o.0.0', 'u.0.1', arrow: true, tone: Tone.active));
  r.step(
    'An order stores only the 7',
    'We don’t copy Ada’s email into the order. The number is enough to find her.',
    code: ['user_id INTEGER NOT NULL REFERENCES users(id)'],
    ms: 1300,
  );
  orders.add(['7', '42', 'draft'], from: ['u.0.1', null, null]);
  orders.tone(1, Tone.active, [0]);
  r.link(const Link('l2', 'o.1.0', 'u.0.1', arrow: true, tone: Tone.active));
  r.step(
    'A second order points to her too',
    'One user can have many orders. Each order belongs to one user.',
    code: ['user_id INTEGER NOT NULL REFERENCES users(id)'],
    ms: 1300,
  );
  users.set(0, 0, 'ada@new.example', tone: Tone.good);
  r.step(
    'Ada changes her email',
    'We change it in one place. Both orders are still correct, because 7 didn’t change.',
  );
  users.tone(0, Tone.plain, [0]);
  orders
    ..tone(0, Tone.good)
    ..tone(1, Tone.good);
  r.step('Find Ada’s orders', 'Look for user_id 7 in orders. Both rows match.');
  return r;
}

DryRun createTableScene() {
  final r = DryRun(262);
  const columns = ['name', 'price_cents', 'sku'], widths = [94.0, 82.0, 70.0];
  final incoming = Sheet(
    r,
    'i',
    'waiting to be saved',
    columns,
    widths,
    top: 4,
    rows: [
      ['Notebook', '999', 'NB-1'],
      ['Pen', '-50', 'PEN-1'],
      ['Pad', '300', 'NB-1'],
    ],
  );
  final products = Sheet(r, 'p', 'products', columns, widths, top: 154);
  r.step(
    'The table has rules',
    'Every row must pass them, no matter which app tries to save it.',
    code: ['CREATE TABLE products ('],
  );
  incoming.tone(0, Tone.active);
  r.step(
    'Check Notebook',
    'It has a name, the price isn’t negative, and nobody else uses NB-1.',
    code: ['name TEXT NOT NULL', 'price_cents INTEGER', 'sku TEXT NOT NULL'],
  );
  incoming.tone(0, Tone.faded);
  products.add(
    ['Notebook', '999', 'NB-1'],
    from: incoming.row(0),
    tone: Tone.good,
  );
  r.step('Notebook is saved', 'Every rule passed.', ms: 1200);
  incoming
    ..tone(1, Tone.active)
    ..tone(1, Tone.bad, [1]);
  r.step(
    'Pen is refused',
    'A price of -50 breaks the rule that prices can’t be below 0.',
    code: ['price_cents INTEGER'],
  );
  incoming
    ..tone(1, Tone.faded)
    ..tone(2, Tone.active)
    ..tone(2, Tone.bad, [2]);
  products
    ..tone(0, Tone.plain)
    ..tone(0, Tone.bad, [2]);
  r.step(
    'Pad is refused',
    'NB-1 already belongs to Notebook, and a SKU must be unique.',
    code: ['sku TEXT NOT NULL'],
  );
  incoming.tone(2, Tone.faded);
  products.tone(0, Tone.good);
  r.step(
    'Only good data gets in',
    'The app should check first and explain the problem. The table is the final guard.',
  );
  return r;
}

DryRun insertRowsScene() {
  final r = DryRun(248)
    ..text('shape', 'INSERT INTO products … VALUES', 170, 12);
  const values = ['Notebook', '999', 'NB-1'];
  const xs = [82.0, 178.0, 264.0], widths = [104.0, 72.0, 84.0];
  for (var i = 0; i < 3; i++) {
    r.put(Actor('q$i', '?', xs[i], 44, w: widths[i], h: 34));
  }
  final products = Sheet(
    r,
    'p',
    'products',
    ['name', 'price_cents', 'sku'],
    [96, 82, 72],
    top: 160,
  );
  r.step(
    'Send the shape first',
    'The question marks are empty places. The database now knows exactly what this command does.',
    code: ['INSERT INTO products', 'VALUES (?, ?, ?)'],
  );
  r.text('valueName', 'values from the form', 170, 134);
  for (var i = 0; i < 3; i++) {
    r.put(
      Actor(
        'v$i',
        values[i],
        xs[i],
        108,
        w: widths[i],
        h: 30,
        size: 14,
        tone: Tone.active,
      ),
    );
  }
  r.step(
    'The values travel separately',
    'They come from a person, so we never paste them into the command.',
  );
  for (var i = 0; i < 3; i++) {
    r
      ..remove('v$i', to: 'q$i')
      ..change('q$i', label: values[i], tone: Tone.active);
  }
  r.remove('valueName');
  r.step(
    'Each value fills one place',
    'Even text that looks like SQL is stored as plain text here. It can’t change the command.',
    code: ['VALUES (?, ?, ?)'],
    ms: 1300,
  );
  products.add(values, from: ['q0', 'q1', 'q2'], tone: Tone.good);
  r.step(
    'One row is saved',
    'The table’s rules passed, so the product is stored.',
    code: ['INSERT INTO products'],
    ms: 1300,
  );
  for (var i = 0; i < 3; i++) {
    r.change('q$i', label: '?', tone: Tone.plain);
  }
  r.step('Use the same shape again', 'The next product needs only new values.');
  return r;
}

DryRun selectColumnsScene() {
  final r = DryRun(230);
  final source = Sheet(
    r,
    's',
    'products',
    ['id', 'name', 'price_cents', 'note'],
    [36, 84, 80, 88],
    top: 4,
    rows: [
      ['1', 'Notebook', '999', 'private'],
      ['2', 'Pen', '150', 'private'],
    ],
  );
  final result = Sheet(
    r,
    'r',
    'result',
    ['id', 'name', 'price_cents'],
    [36, 84, 80],
    top: 130,
  );
  r.step(
    'Two full rows',
    'Each product has four columns, including a private note.',
    code: ['FROM products'],
  );
  for (var i = 0; i < 2; i++) {
    source
      ..tone(i, Tone.active, [0, 1, 2])
      ..tone(i, Tone.faded, [3]);
  }
  r.step(
    'Pick three columns',
    'We named id, name and price_cents. The note isn’t on the list.',
    code: ['SELECT id, name, price_cents'],
  );
  for (final (i, values) in [
    ['1', 'Notebook', '999'],
    ['2', 'Pen', '150'],
  ].indexed) {
    result.add(
      values,
      from: source.row(i).take(3).toList(),
      tone: Tone.good,
      delay: i * .25,
    );
  }
  r.step(
    'Copy only those into the result',
    'Less data travels, and the private note stays in the database.',
    code: ['SELECT id, name, price_cents'],
    ms: 1500,
  );
  source.all(Tone.plain);
  r.step(
    'The table hasn’t changed',
    'SELECT only reads. The original rows still have all four columns.',
  );
  return r;
}

DryRun whereNullScene() {
  final r = DryRun(248)
    ..text('ask', 'user 7’s orders that haven’t shipped', 170, 10);
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'user_id', 'status', 'shipped_at'],
    [40, 62, 74, 80],
    top: 24,
    rows: [
      ['41', '7', 'paid', 'NULL'],
      ['42', '7', 'shipped', '10 May'],
      ['43', '8', 'paid', 'NULL'],
    ],
  );
  final result = Sheet(r, 'r', 'result', ['id', 'status'], [50, 80], top: 178);
  const where = ['WHERE user_id = ? AND shipped_at IS NULL'];
  r.step(
    'Test every row',
    'A row must pass both checks to be returned. NULL means “no value yet”.',
    code: where,
  );
  orders
    ..tone(0, Tone.active)
    ..tone(0, Tone.good, [1, 3]);
  result.add(
    ['41', 'paid'],
    from: ['o.0.0', 'o.0.2'],
    tone: Tone.good,
    delay: .3,
  );
  r.step(
    'Order 41 passes both',
    'It belongs to user 7, and shipped_at has no value.',
    code: where,
    ms: 1300,
  );
  orders
    ..tone(0, Tone.plain)
    ..tone(1, Tone.active)
    ..tone(1, Tone.good, [1])
    ..tone(1, Tone.bad, [3]);
  r.step(
    'Order 42 has already shipped',
    'Right owner, but shipped_at has a date. It’s left out.',
    code: where,
  );
  orders
    ..tone(1, Tone.faded)
    ..tone(2, Tone.active)
    ..tone(2, Tone.bad, [1]);
  r.step(
    'Order 43 belongs to someone else',
    'It hasn’t shipped, but its owner is user 8.',
    code: where,
  );
  orders
    ..tone(0, Tone.good)
    ..tone(2, Tone.faded);
  r.step(
    'One order is returned',
    'Write IS NULL, not = NULL. Comparing with NULL is never true, so = would find nothing.',
    code: where,
  );
  return r;
}

DryRun sortPageScene() {
  final r = DryRun(178);
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'created_at', 'status'],
    [50, 86, 76],
    top: 8,
    rows: [
      ['41', '09:00', 'paid'],
      ['42', '10:00', 'draft'],
      ['43', '10:00', 'paid'],
      ['44', '08:00', 'paid'],
    ],
  );
  r.step(
    'No order is promised yet',
    'Without ORDER BY, the database may return rows in any order it likes.',
    code: ['SELECT id, created_at, status FROM orders'],
  );
  for (var i = 0; i < 4; i++) {
    orders.tone(i, Tone.active, [1]);
  }
  orders
    ..place(1, 0)
    ..place(2, 1)
    ..place(0, 2)
    ..place(3, 3);
  r.step(
    'Newest time first',
    'The two 10:00 orders move to the top. They’re tied, so either could come first.',
    code: ['ORDER BY created_at DESC, id DESC'],
    ms: 1400,
  );
  orders
    ..all(Tone.plain)
    ..tone(1, Tone.active, [0])
    ..tone(2, Tone.active, [0])
    ..place(2, 0)
    ..place(1, 1);
  r.step(
    'Break the tie with id',
    '43 is higher than 42, so it goes first. Now the order is the same every time.',
    code: ['ORDER BY created_at DESC, id DESC'],
    ms: 1300,
  );
  orders
    ..tone(2, Tone.good)
    ..tone(1, Tone.good)
    ..tone(0, Tone.faded)
    ..tone(3, Tone.faded);
  r.step(
    'Keep one page',
    'LIMIT keeps the first rows. The lesson uses 20; here a page of 2 shows the idea.',
    code: ['LIMIT 20'],
  );
  return r;
}

DryRun aggregatesScene() {
  final r = DryRun(278);
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'status', 'total_cents'],
    [50, 76, 86],
    top: 4,
    rows: [
      ['41', 'paid', '900'],
      ['42', 'draft', '300'],
      ['43', 'paid', '600'],
    ],
  );
  final result = Sheet(
    r,
    'r',
    'result',
    ['order_count', 'revenue_cents'],
    [92, 104],
    top: 204,
  );
  r.step(
    'Three orders',
    'We want one answer about all the paid ones.',
    code: ['FROM orders WHERE status ='],
  );
  orders
    ..tone(0, Tone.active)
    ..tone(1, Tone.faded)
    ..tone(2, Tone.active);
  r.step(
    'Leave out the draft',
    'WHERE runs first, so the draft is never counted.',
    code: ['FROM orders WHERE status ='],
  );
  result.add(['2', ''], tone: Tone.good);
  r.step(
    'Count the rows left',
    'COUNT(*) sees two rows.',
    code: ['SELECT COUNT(*) AS order_count'],
  );
  r.equation(
    ['900', '+', '600', '=', '1500'],
    from: {0: 'o.0.2', 2: 'o.2.2'},
    y: 164,
  );
  r.step(
    'Add up their totals',
    'SUM adds 900 and 600.',
    code: ['COALESCE(SUM(total_cents), 0)'],
    ms: 1500,
  );
  final sum = r.result;
  r
    ..clearEquation()
    ..remove('r.0.1')
    ..pill(
      'total',
      '1500',
      170 + 48,
      251,
      w: 104,
      h: 26,
      tone: Tone.good,
      from: sum,
    );
  r.step(
    'Many rows became one',
    'If nothing were paid, SUM would give NULL. COALESCE turns that into 0.',
    code: ['COALESCE(SUM(total_cents), 0)'],
    ms: 1200,
  );
  return r;
}

DryRun groupHavingScene() {
  final r = DryRun(252);
  const orders = [('41', 7), ('42', 8), ('43', 7)];
  for (final (i, (id, user)) in orders.indexed) {
    r.pill('o$id', '#$id · user $user', 62 + i * 108, 20, w: 100);
  }
  r.step(
    'Three paid orders',
    'We want the users with at least two of them.',
    code: ['FROM orders WHERE status ='],
  );
  r
    ..area('g7', 'user 7', 92, 122, 150, 92)
    ..area('g8', 'user 8', 248, 122, 150, 92)
    ..change('o41', x: 92, y: 102, tone: Tone.active)
    ..change('o43', x: 92, y: 138, tone: Tone.active)
    ..change('o42', x: 248, y: 102, tone: Tone.active);
  r.step(
    'Put each user’s orders together',
    'GROUP BY makes one group for user 7 and one for user 8.',
    code: ['GROUP BY user_id'],
    ms: 1400,
  );
  r
    ..paint(['o41', 'o42', 'o43'], Tone.plain)
    ..pill('c7', '2 orders', 92, 196, tone: Tone.active, from: 'o43')
    ..pill('c8', '1 order', 248, 196, tone: Tone.active, from: 'o42');
  r.step(
    'Count each group',
    'Every group becomes one row with its own count.',
    code: ['SELECT user_id, COUNT(*) AS paid_orders'],
    ms: 1200,
  );
  r
    ..change('c7', tone: Tone.good)
    ..change('c8', tone: Tone.bad);
  r.step(
    'Test the groups',
    'HAVING checks each count. User 8 has only 1, so that group is dropped.',
    code: ['HAVING COUNT(*) >= 2'],
  );
  r
    ..remove('o42')
    ..remove('g8')
    ..remove('g8.title')
    ..remove('c8')
    ..change('g7', tone: Tone.good)
    ..pill(
      'result',
      'result: user 7 → 2',
      170,
      236,
      tone: Tone.good,
      from: 'c7',
    );
  r.step(
    'User 7 is the answer',
    'WHERE removes rows before grouping. HAVING removes groups after counting.',
    ms: 1200,
  );
  return r;
}

DryRun joinsScene() {
  final r = DryRun(248);
  final users = Sheet(
    r,
    'u',
    'users',
    ['id', 'email'],
    [32, 96],
    left: 8,
    top: 4,
    rows: [
      ['7', 'ada@…'],
      ['8', 'lin@…'],
    ],
  );
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'user_id'],
    [44, 62],
    left: 222,
    top: 4,
    rows: [
      ['41', '7'],
    ],
  );
  final result = Sheet(
    r,
    'r',
    'result',
    ['id', 'email', 'order_id'],
    [32, 96, 72],
    top: 142,
  );
  const join = ['LEFT JOIN orders AS o ON o.user_id = u.id'];
  r.step(
    'Two tables, one question',
    'Show every user, with their order if they have one.',
    code: ['FROM users AS u'],
  );
  users.tone(0, Tone.active);
  orders.tone(0, Tone.active);
  r.link(const Link('match', 'u.0.1', 'o.0.0', tone: Tone.active));
  r.step(
    'Ada matches order 41',
    'The order’s user_id is 7, and so is Ada’s id.',
    code: join,
  );
  result.add(
    ['7', 'ada@…', '41'],
    from: ['u.0.0', 'u.0.1', 'o.0.0'],
    tone: Tone.good,
  );
  r.step(
    'Join them into one row',
    'The result takes columns from both tables.',
    code: ['SELECT u.id, u.email, o.id AS order_id'],
    ms: 1300,
  );
  r.unlink('match');
  users
    ..tone(0, Tone.faded)
    ..tone(1, Tone.active);
  orders.tone(0, Tone.faded);
  r.step(
    'Lin has no order',
    'No order has user_id 8, so there is nothing to join.',
    code: join,
  );
  result.add(['8', 'lin@…', 'NULL'], from: ['u.1.0', 'u.1.1', null]);
  result.tone(1, Tone.active, [2]);
  r.step(
    'LEFT JOIN keeps Lin anyway',
    'The missing order shows as NULL.',
    code: join,
    ms: 1300,
  );
  users.all(Tone.plain);
  orders.all(Tone.plain);
  result.tone(1, Tone.faded);
  r.step(
    'INNER JOIN would drop Lin',
    'It keeps only rows that match on both sides. Pick the one that fits your question.',
  );
  return r;
}

DryRun manyToManyScene() {
  final r = DryRun(268);
  Sheet(
    r,
    'o',
    'orders',
    ['id'],
    [56],
    left: 40,
    top: 4,
    rows: [
      ['41'],
    ],
  );
  Sheet(
    r,
    'p',
    'products',
    ['id', 'name'],
    [36, 92],
    left: 176,
    top: 4,
    rows: [
      ['1', 'Notebook'],
      ['2', 'Pen'],
    ],
  );
  final items = Sheet(
    r,
    'i',
    'order_items',
    ['order_id', 'product_id', 'quantity'],
    [74, 82, 72],
    top: 134,
  );
  r.step(
    'Many orders, many products',
    'An order holds several products, and a product appears in several orders. Neither table has room for that.',
  );
  r.paint(['o.0.0', 'p.0.0', 'p.0.1'], Tone.active);
  items.add(
    ['41', '1', '2'],
    from: ['o.0.0', 'p.0.0', null],
    tone: Tone.active,
  );
  r.step(
    'Give the pair its own row',
    'This row says order 41 contains product 1, and that there are 2 of them.',
    code: [
      'order_id INTEGER NOT NULL REFERENCES orders(id)',
      'product_id INTEGER NOT NULL REFERENCES products(id)',
    ],
    ms: 1300,
  );
  items.tone(0, Tone.good);
  r
    ..paint(['p.0.0', 'p.0.1'], Tone.plain)
    ..paint(['p.1.0', 'p.1.1'], Tone.active);
  items.add(
    ['41', '2', '1'],
    from: ['o.0.0', 'p.1.0', null],
    tone: Tone.active,
  );
  r.step(
    'Add the pen',
    'Another pair, another row. The quantity belongs to the pair.',
    code: ['quantity INTEGER NOT NULL CHECK (quantity > 0)'],
    ms: 1300,
  );
  items
    ..tone(1, Tone.good)
    ..add(['41', '1', '1'], tone: Tone.bad);
  r
    ..paint(['p.1.0', 'p.1.1'], Tone.plain)
    ..paint(['p.0.0', 'p.0.1'], Tone.active);
  r.step(
    'The same pair again?',
    'Order 41 already has product 1. The primary key refuses a second row.',
    code: ['PRIMARY KEY (order_id, product_id)'],
  );
  items
    ..drop(2)
    ..set(0, 2, '3', tone: Tone.active);
  r.step(
    'Raise the quantity instead',
    'One row per pair keeps totals simple and correct.',
  );
  return r;
}

DryRun existsScene() {
  final r = DryRun(244);
  final users = Sheet(
    r,
    'u',
    'users',
    ['id', 'email'],
    [36, 88],
    left: 8,
    top: 4,
    rows: [
      ['7', 'ada@…'],
      ['8', 'lin@…'],
    ],
  );
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'user_id'],
    [44, 62],
    left: 214,
    top: 4,
    rows: [
      ['41', '7'],
      ['42', '7'],
    ],
  );
  final result = Sheet(r, 'r', 'result', ['id', 'email'], [36, 88], top: 166);
  const inner = ['SELECT 1 FROM orders AS o WHERE o.user_id = u.id'];
  r.step(
    'Who has ordered anything?',
    'We need yes or no for each user, not a list of their orders.',
    code: ['SELECT u.id, u.email FROM users AS u'],
  );
  users.tone(0, Tone.active);
  orders.tone(0, Tone.good);
  r
    ..link(const Link('look', 'u.0.1', 'o.0.0', arrow: true, tone: Tone.active))
    ..text('verdict', 'yes', 170, 126, tone: Tone.good, size: 16);
  r.step(
    'Ada: one match is enough',
    'Order 41 belongs to user 7. The search can stop there and skip order 42.',
    code: inner,
  );
  result.add(['7', 'ada@…'], from: users.row(0), tone: Tone.good);
  r.step(
    'Ada goes into the result once',
    'A plain join would have listed her twice, once for each order.',
    code: ['WHERE EXISTS ('],
    ms: 1200,
  );
  users
    ..tone(0, Tone.plain)
    ..tone(1, Tone.active);
  orders.all(Tone.faded);
  r
    ..unlink('look')
    ..text('verdict', 'no', 170, 126, tone: Tone.bad, size: 16);
  r.step(
    'Lin: no match',
    'No order has user_id 8, so Lin is left out.',
    code: inner,
  );
  users.tone(1, Tone.faded);
  orders.all(Tone.plain);
  r.remove('verdict');
  r.step(
    'Each buyer appears once',
    'Use EXISTS when you only need to know whether something is there.',
  );
  return r;
}

DryRun ctesScene() {
  final r = DryRun(284);
  final orders = Sheet(
    r,
    'o',
    'paid orders',
    ['user_id', 'total_cents'],
    [66, 86],
    top: 2,
    rows: [
      ['7', '6000'],
      ['7', '5000'],
      ['8', '3000'],
    ],
  );
  final spend = Sheet(
    r,
    's',
    'spend',
    ['user_id', 'cents'],
    [66, 86],
    top: 178,
  );
  r.step(
    'Who spent at least 10000 cents?',
    'It’s easier in two small questions: how much did each user spend, and who passed 10000?',
    code: ['FROM orders WHERE status ='],
  );
  orders
    ..tone(0, Tone.active)
    ..tone(1, Tone.active);
  r.equation(
    ['6000', '+', '5000', '=', '11000'],
    from: {0: 'o.0.1', 2: 'o.1.1'},
    y: 154,
  );
  r.step(
    'Add up user 7',
    'Two orders come to 11000 cents.',
    code: ['SELECT user_id, SUM(total_cents) AS cents', 'GROUP BY user_id'],
    ms: 1500,
  );
  final sum = r.result;
  r.clearEquation();
  orders
    ..all(Tone.faded)
    ..tone(2, Tone.active);
  spend
    ..add(['7', '11000'], from: ['o.0.0', sum])
    ..add(['8', '3000'], from: orders.row(2), delay: .2);
  r.step(
    'Name the answer “spend”',
    'WITH gives this small result a name. The next question can use it like a table.',
    code: ['WITH spend AS ('],
    ms: 1500,
  );
  orders.tone(2, Tone.faded);
  spend
    ..tone(0, Tone.good)
    ..tone(1, Tone.bad, [1]);
  r.step(
    'Now ask the second question',
    '11000 passes. 3000 doesn’t.',
    code: ['SELECT user_id, cents FROM spend'],
  );
  spend.tone(1, Tone.faded);
  r.step(
    'User 7 is the answer',
    'The query reads from top to bottom, one idea at a time.',
    code: ['SELECT user_id, cents FROM spend'],
  );
  return r;
}

DryRun windowsScene() {
  final r = DryRun(152);
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'user_id', 'created_at', 'rank'],
    [44, 64, 84, 50],
    top: 6,
    rows: [
      ['41', '7', 'Monday', ''],
      ['43', '8', 'Tuesday', ''],
      ['42', '7', 'Friday', ''],
    ],
  );
  r.step(
    'Find each user’s newest order',
    'GROUP BY would squash the orders together. We want to keep every row.',
    code: ['FROM orders'],
  );
  orders
    ..tone(0, Tone.active, [1])
    ..tone(2, Tone.active, [1])
    ..place(2, 1)
    ..place(1, 2);
  r.step(
    'Put each user’s orders together',
    'PARTITION BY makes a set for user 7 and a set for user 8. No rows disappear.',
    code: ['PARTITION BY user_id ORDER BY'],
    ms: 1400,
  );
  orders
    ..all(Tone.plain)
    ..tone(0, Tone.active, [2])
    ..tone(2, Tone.active, [2])
    ..place(2, 0)
    ..place(0, 1);
  r.step(
    'Newest first inside each set',
    'Friday is newer than Monday, so 42 moves above 41.',
    code: ['PARTITION BY user_id ORDER BY'],
    ms: 1300,
  );
  orders
    ..all(Tone.plain)
    ..set(2, 3, '1', tone: Tone.good)
    ..set(0, 3, '2', tone: Tone.active)
    ..set(1, 3, '1', tone: Tone.good);
  r.step(
    'Number the rows',
    'Counting starts again at 1 for user 8.',
    code: ['SELECT id, user_id, created_at', 'ROW_NUMBER() OVER ('],
  );
  orders
    ..tone(2, Tone.good)
    ..tone(1, Tone.good)
    ..tone(0, Tone.faded);
  r.step(
    'Rank 1 is each user’s newest',
    'All three orders are still here, and each one now knows its place.',
  );
  return r;
}

DryRun updateDeleteScene() {
  final r = DryRun(196)
    ..text('ask', 'mark order 41 as shipped, only if it is paid', 170, 10);
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'status', 'shipped_at'],
    [50, 84, 90],
    top: 26,
    rows: [
      ['41', 'paid', 'NULL'],
      ['42', 'draft', 'NULL'],
      ['43', 'shipped', '9 May'],
    ],
  );
  const where = ['WHERE id = ? AND status ='];
  r.text('changed', '', 170, 176);
  r.step(
    'Three orders',
    'Without a WHERE, UPDATE would change every one of them.',
    code: ['UPDATE orders SET status ='],
  );
  orders
    ..tone(0, Tone.active, [0])
    ..tone(1, Tone.faded)
    ..tone(2, Tone.faded);
  r.step('Find the right id', 'Only one row has id 41.', code: where);
  orders.tone(0, Tone.active, [0, 1]);
  r.step(
    'Is it still paid?',
    'Yes. This stops us from shipping a draft, or shipping the same order twice.',
    code: where,
  );
  orders
    ..set(0, 1, 'shipped', tone: Tone.good)
    ..set(0, 2, '10 May', tone: Tone.good);
  r.text('changed', '1 row changed', 170, 176, tone: Tone.good, size: 15);
  r.step(
    'Change that one row',
    'Check the number of changed rows. It should be 1.',
    code: ['UPDATE orders SET status ='],
    ms: 1200,
  );
  orders
    ..tone(0, Tone.plain)
    ..tone(0, Tone.bad, [1]);
  r.text('changed', '0 rows changed', 170, 176, tone: Tone.bad, size: 15);
  r.step(
    'Run it again by mistake',
    'The order isn’t paid any more, so nothing changes. The app can tell the person why.',
    code: where,
  );
  return r;
}

DryRun transactionsScene() {
  final r = DryRun(260)
    ..area('tx', 'transaction', 170, 62, 320, 60)
    ..area('db', 'saved in the database', 170, 186, 320, 60);
  r.change('tx', tone: Tone.active);
  r.step(
    'Open a transaction',
    'Nothing inside it is final until we say so.',
    code: ['BEGIN IMMEDIATE'],
  );
  r.pill('o', 'order 41', 91, 62, tone: Tone.active);
  r.step(
    'Write the order',
    'It’s only inside the transaction for now.',
    code: ['INSERT INTO orders (user_id, status, total_cents)'],
  );
  r.pill('i', 'item: 2 notebooks', 216, 62, tone: Tone.active);
  r.step(
    'Write its item',
    'An order without items would make no sense, so the two belong together.',
    code: ['INSERT INTO order_items'],
  );
  r
    ..change('o', y: 186, tone: Tone.good)
    ..change('i', y: 186, tone: Tone.good)
    ..change('tx', tone: Tone.plain);
  r.step(
    'Commit',
    'Both are saved at the same moment.',
    code: ['COMMIT'],
    ms: 1300,
  );
  r
    ..change('tx', tone: Tone.active)
    ..pill('o2', 'order 42', 91, 62, tone: Tone.active)
    ..pill('i2', 'item fails', 216, 62, tone: Tone.bad, delay: .4);
  r.step(
    'Now one write fails',
    'Order 42 was written, but its item broke a rule.',
    code: ['INSERT INTO order_items'],
    ms: 1200,
  );
  r
    ..remove('o2')
    ..remove('i2')
    ..change('tx', tone: Tone.plain);
  r.step(
    'Roll back',
    'Both disappear. The database never keeps half an order.',
  );
  return r;
}

DryRun upsertScene() {
  final r = DryRun(236);
  const columns = ['sku', 'name', 'price_cents'], widths = [70.0, 92.0, 84.0];
  final incoming = Sheet(r, 'i', 'arriving', columns, widths, top: 4);
  final products = Sheet(
    r,
    'p',
    'products',
    columns,
    widths,
    top: 128,
    rows: [
      ['NB-1', 'Notebook', '999'],
    ],
  );
  incoming.add(['NB-1', 'Notebook', '1099'], tone: Tone.active);
  r.step(
    'A new price list arrives',
    'Some products are new, and some we already have.',
    code: ['INSERT INTO products (sku, name, price_cents)'],
  );
  incoming.tone(0, Tone.bad, [0]);
  products.tone(0, Tone.bad, [0]);
  r.step(
    'NB-1 is already taken',
    'A plain INSERT would stop here with an error.',
    code: ['ON CONFLICT(sku) DO UPDATE SET'],
  );
  incoming.tone(0, Tone.faded);
  products
    ..tone(0, Tone.plain, [0])
    ..set(0, 1, 'Notebook', tone: Tone.good)
    ..set(0, 2, '1099', tone: Tone.good);
  for (final (c, id) in [(1, 'name'), (2, 'price')]) {
    final cell = r.actor(products.cell(0, c));
    r.put(
      Actor(
        'new.$id',
        cell.label,
        cell.x,
        cell.y,
        w: cell.w,
        h: cell.h,
        size: cell.size,
        tone: Tone.good,
        from: incoming.cell(0, c),
      ),
    );
  }
  r.step(
    'Update that row instead',
    '“excluded” means the row that was arriving. Its name and price replace the old ones.',
    code: ['name = excluded.name', 'price_cents = excluded.price_cents'],
    ms: 1300,
  );
  products.all(Tone.plain);
  r
    ..remove('new.name')
    ..remove('new.price');
  incoming.add(['PEN-1', 'Pen', '150'], tone: Tone.active);
  r.step('Next: PEN-1', 'Nobody uses this SKU yet, so there’s no conflict.');
  incoming.tone(1, Tone.faded);
  products.add(['PEN-1', 'Pen', '150'], from: incoming.row(1), tone: Tone.good);
  r.step(
    'Insert it as usual',
    'One command handled both cases, and there are no duplicates.',
    code: ['VALUES (?, ?, ?)'],
    ms: 1200,
  );
  return r;
}

DryRun indexesScene() {
  const rows = [
    ('41', '7'),
    ('42', '8'),
    ('43', '7'),
    ('44', '9'),
    ('45', '8'),
    ('46', '7'),
  ];
  final r = DryRun(262);
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'user_id'],
    [46, 64],
    left: 22,
    top: 4,
    rows: [
      for (final (id, user) in rows) [id, user],
    ],
  );
  r.put(
    const Actor(
      'scan',
      '',
      78.5,
      51,
      w: 128,
      h: 32,
      look: Look.frame,
      tone: Tone.active,
    ),
  );
  r.step(
    'Find user 7’s orders',
    'The rows are in the order they were added, so user 7 could be anywhere.',
    code: ['WHERE user_id = ? ORDER BY'],
  );
  r.change('scan', y: 196);
  for (final (i, (_, user)) in rows.indexed) {
    orders.tone(i, user == '7' ? Tone.good : Tone.faded);
  }
  r.text(
    'cost',
    'checked 6 rows',
    78,
    238,
    tone: Tone.bad,
    size: 14,
    delay: .7,
  );
  r.step(
    'Without an index: read everything',
    'All 6 rows are checked to find 3. With a million orders, that’s a million checks.',
    ms: 2200,
  );
  r
    ..remove('scan')
    ..remove('cost');
  orders.all(Tone.plain);
  final index = Sheet(
    r,
    'x',
    'index',
    ['user_id', 'order'],
    [64, 56],
    left: 196,
    top: 4,
  );
  final sorted = [5, 2, 0, 4, 1, 3];
  for (final (slot, i) in sorted.indexed) {
    index.add(
      [rows[i].$2, rows[i].$1],
      from: ['o.$i.1', 'o.$i.0'],
      delay: slot * .06,
    );
  }
  r.step(
    'Build an index',
    'It’s a second list, sorted by user and then newest first. Each entry points to its row.',
    code: ['CREATE INDEX', 'ON orders(user_id, created_at DESC, id DESC)'],
    ms: 2000,
  );
  for (var i = 0; i < 6; i++) {
    index.tone(i, i < 3 ? Tone.good : Tone.faded);
  }
  r.text('cost', 'read 3 entries', 258, 238, tone: Tone.good, size: 14);
  r.step(
    'With the index: jump straight there',
    'User 7’s orders sit side by side, already sorted. The rest is never read.',
    code: ['WHERE user_id = ? ORDER BY'],
  );
  index.all(Tone.plain);
  r.text('cost', 'one more list to keep up to date', 170, 238);
  r.step(
    'Indexes aren’t free',
    'Every new order must update the index too. Add one for searches you really make.',
    code: ['EXPLAIN QUERY PLAN'],
  );
  return r;
}

DryRun normalizationScene() {
  final r = DryRun(276);
  final products = Sheet(
    r,
    'p',
    'products',
    ['id', 'name', 'price_cents'],
    [36, 92, 84],
    top: 2,
    rows: [
      ['1', 'Notebook', '999'],
    ],
  );
  final items = Sheet(
    r,
    'i',
    'order_items',
    ['order_id', 'product_id', 'unit_price_cents'],
    [70, 78, 114],
    top: 90,
  );
  final receipt = Sheet(
    r,
    'r',
    'receipt for order 41',
    ['name', 'quantity', 'paid'],
    [92, 70, 70],
    top: 184,
  );
  products.tone(0, Tone.active, [0, 2]);
  items.add(['41', '1', '999'], from: [null, 'p.0.0', 'p.0.2']);
  r.step(
    'Someone buys a notebook',
    'The order item points to product 1 and copies today’s price, 999.',
    ms: 1300,
  );
  products
    ..tone(0, Tone.plain)
    ..set(0, 2, '1199', tone: Tone.active);
  r.step(
    'Later, the price goes up',
    'The catalog now says 1199. The old order still says 999.',
  );
  products
    ..tone(0, Tone.plain)
    ..tone(0, Tone.active, [0, 1]);
  items.tone(0, Tone.active, [1, 2]);
  r.step(
    'Build the receipt',
    'Follow product_id to get the name. Take the price from the order item.',
    code: ['JOIN products AS p ON p.id = oi.product_id'],
  );
  receipt.add(
    ['Notebook', '1', '999'],
    from: ['p.0.1', null, 'i.0.2'],
    tone: Tone.good,
  );
  r.step(
    'The receipt shows what they paid',
    'Names live in one place. A price that was paid is part of history, so it’s copied on purpose.',
    code: ['SELECT oi.order_id, p.name, oi.quantity, oi.unit_price_cents'],
    ms: 1300,
  );
  return r;
}

DryRun migrationsScene() {
  final r = DryRun(208)..pill('version', 'schema version 1', 170, 18);
  final products = Sheet(
    r,
    'p',
    'products',
    ['id', 'name'],
    [44, 96],
    left: 58,
    top: 44,
    rows: [
      ['1', 'Notebook'],
      ['2', 'Pen'],
    ],
  );
  r.text('status', '', 170, 176);
  r.step(
    'The shop is already running',
    'Real products are in this table, so we can’t delete it and start again.',
  );
  r.change('version', tone: Tone.active);
  r.step(
    'Check the version first',
    'Version 1 means the change hasn’t been made here yet.',
  );
  r.text('newHead', 'is_active', 242, 69, size: 11.5);
  for (var i = 0; i < 2; i++) {
    r.pill(
      'n$i',
      '1',
      242,
      91 + i * 29,
      w: 76,
      h: 26,
      tone: Tone.good,
      delay: .2,
    );
  }
  r.step(
    'Add one column',
    'Existing products need a value too. The default gives them all 1.',
    code: ['ALTER TABLE products', 'ADD COLUMN is_active'],
    ms: 1300,
  );
  r.text(
    'status',
    'index on is_active added',
    170,
    176,
    tone: Tone.active,
    size: 14,
  );
  r.step(
    'Add its index',
    'Finding active products stays fast.',
    code: ['CREATE INDEX idx_products_active'],
  );
  r
    ..change('version', label: 'schema version 2', tone: Tone.good)
    ..paint(['n0', 'n1'], Tone.plain)
    ..remove('status');
  products.all(Tone.plain);
  r.step(
    'Write down that it’s done',
    'Next time, version 2 tells us to skip this change. It never runs twice.',
  );
  return r;
}

DryRun accessControlScene() {
  final r = DryRun(230)
    ..pill('who', 'signed in: user 7', 170, 18, tone: Tone.active);
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'user_id', 'total_cents'],
    [50, 70, 90],
    top: 44,
    rows: [
      ['41', '7', '900'],
      ['42', '8', '600'],
    ],
  );
  const where = ['WHERE id = ? AND user_id = ?'];
  r.step(
    'The server knows who is asking',
    'User 7 comes from the signed-in session, never from the web address.',
  );
  r.pill('ask', 'asks for order 41', 170, 170, tone: Tone.active);
  orders
    ..tone(0, Tone.good, [0, 1])
    ..tone(1, Tone.faded);
  r.step(
    'Order 41: both match',
    'The id is 41, and its owner is user 7.',
    code: where,
  );
  r.pill('reply', 'order 41 · 900', 170, 210, tone: Tone.good, from: 'o.0.0');
  r.step('So it’s returned', 'This is Ada’s own order.', ms: 1200);
  r
    ..remove('reply')
    ..pill('ask', 'asks for order 42', 170, 170, tone: Tone.active);
  orders
    ..tone(0, Tone.faded)
    ..tone(1, Tone.plain)
    ..tone(1, Tone.good, [0])
    ..tone(1, Tone.bad, [1]);
  r.step(
    'They change 41 to 42',
    'The id exists, but the owner is user 8. One of the two checks fails.',
    code: where,
  );
  r.pill('reply', 'not found', 170, 210, tone: Tone.bad);
  orders.tone(1, Tone.faded);
  r.step(
    'Nothing comes back',
    'The reply doesn’t even reveal that order 42 exists.',
    code: ['SELECT id, status, total_cents FROM orders'],
  );
  return r;
}

DryRun checkoutScene() {
  final r = DryRun(276)
    ..text('stockName', 'notebooks in stock', 128, 20)
    ..put(const Actor('stock', '3', 236, 20, w: 48, h: 34, size: 17))
    ..area('tx', 'transaction', 170, 142, 320, 50)
    ..area('db', 'saved orders', 170, 236, 320, 50);
  const guard = [
    'UPDATE products SET stock = stock - ?',
    'WHERE id = ? AND stock >= ?',
  ];
  r.step(
    'Ada wants 2 notebooks',
    'Three things must happen together: take the stock, save the order, save the item.',
  );
  r
    ..change('tx', tone: Tone.active)
    ..change('stock', label: '1', tone: Tone.active)
    ..equation(['3', '−', '2', '=', '1'], from: {0: 'stock'}, y: 78);
  r.step(
    'Take the stock, if there’s enough',
    '3 is at least 2, so the update goes ahead and leaves 1.',
    code: ['BEGIN IMMEDIATE', ...guard],
    ms: 1500,
  );
  r
    ..clearEquation()
    ..pill('o', 'order 41', 91, 142, tone: Tone.active)
    ..pill('i', 'item: 2 notebooks', 216, 142, tone: Tone.active, delay: .3);
  r.step(
    'Write the order and its item',
    'They’re still inside the transaction.',
    code: [
      'INSERT INTO orders (user_id, status, total_cents)',
      'INSERT INTO order_items',
    ],
    ms: 1200,
  );
  r
    ..change('o', y: 236, tone: Tone.good)
    ..change('i', y: 236, tone: Tone.good)
    ..change('stock', tone: Tone.good)
    ..change('tx', tone: Tone.plain);
  r.step(
    'Commit all three',
    'Stock, order and item become final together.',
    code: ['COMMIT'],
    ms: 1300,
  );
  r
    ..paint(['o', 'i'], Tone.plain)
    ..change('tx', tone: Tone.active)
    ..change('stock', tone: Tone.bad)
    ..pill('n', '0 rows changed', 170, 142, tone: Tone.bad, delay: .3)
    ..text('ask', '1 is less than 2', 170, 78, tone: Tone.bad, size: 15);
  r.step(
    'Lin wants 2 as well',
    'Only 1 is left, so the guarded update changes nothing.',
    code: guard,
  );
  r
    ..remove('n')
    ..remove('ask')
    ..change('stock', tone: Tone.plain)
    ..change('tx', tone: Tone.plain);
  r.step(
    'Roll back and explain',
    'No order is created and stock never goes below 0. The app says “Only 1 left”.',
    code: ['-- Check that one row changed before continuing.'],
  );
  return r;
}
