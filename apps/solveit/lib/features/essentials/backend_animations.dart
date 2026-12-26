import '../patterns/dry_run.dart';
import 'course_stage.dart';

// One scene per backend lesson. They illustrate the lesson's example; they do
// not run it. The `code` parts point at lines of the lesson's code.

DryRun requestScene() {
  final r = DryRun(236)
    ..lanes({'b': 'Browser', 's': 'Server'})
    ..area('routes', 'what the server can answer', 170, 178, 300, 84)
    ..pill('health', 'GET /health', 170, 160, w: 200)
    ..pill('other', 'anything else', 170, 196, w: 200);
  r.step(
    'Two computers, one question',
    'The browser wants to know if the shop is working. Only the server can say.',
  );
  r.send('GET /health', 'b', 's');
  r.step(
    'The browser sends a request',
    'GET means “let me read something”. /health is the path, which says what.',
    code: ['function handle(request: Request)'],
    ms: 1300,
  );
  r.change('health', tone: Tone.active);
  r.step(
    'The server finds a match',
    'It compares the method and the path with the answers it knows.',
    code: ['if (request.method ==='],
  );
  r
    ..change('health', tone: Tone.good)
    ..send('200 · status: ok', 's', 'b', tone: Tone.good);
  r.step(
    'A response travels back',
    '200 means it worked. The body holds a small piece of data.',
    code: ['return Response.json({ status:'],
    ms: 1300,
  );
  r
    ..change('health', tone: Tone.plain)
    ..send('GET /helth', 'b', 's');
  r.step(
    'Now a path with a typing mistake',
    'The connection still works. The request still arrives.',
    code: ['const path = new URL(request.url).pathname'],
    ms: 1300,
  );
  r
    ..change('other', tone: Tone.bad)
    ..send('404 · Not found', 's', 'b', tone: Tone.bad);
  r.step(
    'The server says “not found”',
    'Getting a reply isn’t the same as success. Always look at the status.',
    code: ['return Response.json({ error:'],
    ms: 1300,
  );
  return r;
}

DryRun httpScene() {
  final r = DryRun(232)..lanes({'a': 'App', 's': 'Server'});
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'status'],
    [60, 80],
    top: 126,
    rows: [
      ['40', 'paid'],
    ],
  );
  r.send('POST /api/orders', 'a', 's');
  r.step(
    'POST asks to create',
    'The method tells everyone what the app wants to do.',
    ms: 1300,
  );
  orders.add(['41', 'paid'], from: ['s', 's'], tone: Tone.active);
  r.step(
    'The server saves a new order',
    'It gets the number 41.',
    code: ['function created(order'],
    ms: 1200,
  );
  r.send('201 · /api/orders/41', 's', 'a', tone: Tone.good);
  r.step(
    'The reply says “created”',
    '201 means something new exists. The Location header says where to find it.',
    code: ['status: 201', 'headers: { Location:'],
    ms: 1300,
  );
  orders.tone(1, Tone.plain);
  r.send('GET /api/orders/41', 'a', 's');
  r.step(
    'GET only reads',
    'The app follows that address. Reading twice changes nothing.',
    ms: 1300,
  );
  orders.tone(1, Tone.good);
  r.send('200 · order 41', 's', 'a', tone: Tone.good);
  r.step(
    'The reply says “here it is”',
    '200 means the read worked.',
    code: ['return Response.json(order'],
    ms: 1300,
  );
  orders.tone(1, Tone.plain);
  r.send('POST with an empty cart', 'a', 's', tone: Tone.bad);
  r.step(
    'What if the request is wrong?',
    'There is nothing to buy in this one.',
    ms: 1300,
  );
  r.send('400 · cart is empty', 's', 'a', tone: Tone.bad);
  r.step(
    'The number says whose turn it is',
    '4xx means the request needs fixing. 5xx means the server has a problem.',
    ms: 1300,
  );
  return r;
}

DryRun routesScene() {
  final r = DryRun(232)
    ..text('t', 'request path', 170, 12)
    ..pill(
      'p',
      '/api/products/12',
      170,
      38,
      w: 170,
      h: 32,
      size: 14,
      tone: Tone.active,
    )
    ..text('t2', 'route: /api/products/ then digits', 170, 76);
  const xs = [62.0, 170.0, 278.0];
  r.step(
    'One path for every product',
    'We don’t write a handler for each product. The last part of the path says which one.',
  );
  for (final (i, part) in ['api', 'products', '12'].indexed) {
    r.pill('s$i', part, xs[i], 112, w: 96, h: 32, size: 14, from: 'p');
  }
  r.step(
    'Compare it piece by piece',
    '“api” and “products” match. The last piece must be digits only.',
    code: ['const match = new URL(request.url).pathname.match('],
    ms: 1300,
  );
  r
    ..paint(['s0', 's1'], Tone.good)
    ..change('s2', tone: Tone.active)
    ..pill('id', 'id = 12', 278, 164, tone: Tone.active, from: 's2', size: 14);
  r.step(
    'Turn “12” into a number',
    'Text from a path is only text. We convert it before using it.',
    code: ['const id = Number(match[1])'],
    ms: 1200,
  );
  r
    ..change('id', tone: Tone.good)
    ..pill(
      'out',
      'load product 12',
      262,
      210,
      tone: Tone.good,
      from: 'id',
      size: 14,
    );
  r.step(
    'The number is safe to use',
    'It’s a whole number above zero, so we can look the product up.',
    code: ['return Number.isSafeInteger(id)'],
    ms: 1200,
  );
  r
    ..remove('id')
    ..remove('out')
    ..change('p', label: '/api/products/abc')
    ..change('s2', label: 'abc', tone: Tone.bad)
    ..pill('no', 'null → 404', 278, 164, tone: Tone.bad, size: 14, delay: .5);
  r.step(
    '“abc” isn’t digits',
    'The path doesn’t match, so the function gives back null.',
    code: ['if (!match) return null'],
  );
  r
    ..change('p', label: '/api/products/0')
    ..change('s2', label: '0', tone: Tone.bad);
  r.step(
    '0 has the right shape, but isn’t real',
    'It matches the route, then fails the “above zero” check. The database is never asked.',
    code: ['return Number.isSafeInteger(id)'],
  );
  return r;
}

DryRun validationScene() {
  const names = ['2', '0', '2.5', '"2"'];
  const xs = [50.0, 130.0, 210.0, 290.0];
  final r = DryRun(268)
    ..text('t', 'quantities people sent', 170, 10)
    ..put(
      const Actor('g1', 'Is it a number?', 170, 92, w: 330, h: 28, size: 13),
    )
    ..put(
      const Actor(
        'g2',
        'Is it whole, from 1 to 99?',
        170,
        166,
        w: 330,
        h: 28,
        size: 13,
      ),
    )
    ..area('ok', 'accepted', 170, 236, 330, 46);
  for (final (i, name) in names.indexed) {
    r.put(Actor('v$i', name, xs[i], 40, w: 52, h: 34, size: 15));
  }
  r.step(
    'Four values arrive',
    'Anyone can send anything to a server. We check each value before using it.',
    code: ['function parseQuantity(value: unknown)'],
  );
  r
    ..change('g1', tone: Tone.active)
    ..change('v3', tone: Tone.bad);
  for (var i = 0; i < 3; i++) {
    r.change('v$i', y: 129, tone: Tone.active);
  }
  r.step(
    'First gate: is it a number?',
    '"2" is in quotes, so it’s text. It stops here.',
    code: ['if (typeof value !=='],
    ms: 1400,
  );
  r
    ..change('g1', tone: Tone.plain)
    ..change('v3', tone: Tone.faded)
    ..change('g2', tone: Tone.active)
    ..change('v0', y: 236, tone: Tone.good)
    ..change('v1', tone: Tone.bad)
    ..change('v2', tone: Tone.bad);
  r.step(
    'Second gate: does it make sense?',
    'Nobody can buy 0 bags or 2.5 bags. Both stop here.',
    code: ['if (!Number.isSafeInteger(value)'],
    ms: 1400,
  );
  r
    ..change('g2', tone: Tone.plain)
    ..paint(['v1', 'v2'], Tone.faded)
    ..change('ok', tone: Tone.good);
  r.step(
    'Only 2 gets through',
    'The rest of the code can now trust this value.',
    code: ['return value;'],
  );
  r.paint(['v1', 'v2', 'v3'], Tone.bad);
  r.step(
    'Tell the person what to fix',
    'The others get a clear 400 reply, such as “Choose from 1 to 99”.',
    code: ['if (typeof value !==', 'if (!Number.isSafeInteger(value)'],
  );
  return r;
}

DryRun repositoryScene() {
  final r = DryRun(236)
    ..lanes({'h': 'Handler', 'p': 'ProductStore', 'd': 'Database'})
    ..area('job1', 'its job', 57, 166, 104, 92)
    ..text('job1a', 'pick the', 57, 156, tone: Tone.plain)
    ..text('job1b', 'reply', 57, 176, tone: Tone.plain)
    ..area('job2', 'its job', 170, 166, 104, 92)
    ..text('job2a', 'know the', 170, 156, tone: Tone.plain)
    ..text('job2b', 'SQL', 170, 176, tone: Tone.plain)
    ..area('job3', 'its job', 283, 166, 104, 92)
    ..text('job3a', 'keep the', 283, 156, tone: Tone.plain)
    ..text('job3b', 'rows', 283, 176, tone: Tone.plain);
  r.step(
    'Three parts, one job each',
    'The handler never writes SQL. It asks the store.',
    code: ['interface ProductStore {'],
  );
  r.send('findById(12)', 'h', 'p');
  r.step(
    'Ask in plain terms',
    'The handler says what it wants, not how to get it.',
    code: ['findById(id: number)'],
    ms: 1200,
  );
  r.send('SELECT … id = 12', 'p', 'd');
  r.step(
    'The store writes the query',
    'All the SQL lives in this one place.',
    ms: 1200,
  );
  r.send('row 12', 'd', 'p');
  r.step('A row comes back', 'The store turns it into a Product.', ms: 1200);
  r.send('Canvas bag', 'p', 'h', tone: Tone.good);
  r.step(
    'The handler gets a product',
    'It has an id, a name and a stock count. The handler replies 200.',
    code: ['type Product ='],
    ms: 1200,
  );
  r.send('null', 'p', 'h', tone: Tone.bad);
  r.step(
    'What if product 99 doesn’t exist?',
    'The store gives back null, and the handler replies 404.',
    code: ['findById(id: number)'],
    ms: 1200,
  );
  r
    ..clearMessage()
    ..change('d', label: 'Test list', tone: Tone.active)
    ..change('p', tone: Tone.good)
    ..change('h', tone: Tone.plain);
  r.step(
    'Swap one part, keep the rest',
    'In a test, the store can read from a simple list. The handler doesn’t notice.',
    code: ['interface ProductStore {'],
  );
  return r;
}

DryRun atomicScene() {
  final r = DryRun(268)
    ..text('sn', 'stock', 122, 24)
    ..put(const Actor('stock', '3', 184, 24, w: 52, h: 36, size: 18))
    ..area('tx', 'transaction', 170, 116, 320, 66)
    ..area('db', 'saved for good', 170, 222, 320, 60);
  const update = ['UPDATE products SET stock'];
  r.step(
    'Two changes belong together',
    'Buying 2 bags means less stock and a new order. One without the other is wrong.',
  );
  r
    ..change('tx', tone: Tone.active)
    ..pill('a', 'stock 3 → 1', 79, 116, tone: Tone.active, from: 'stock');
  r.step(
    'Start, and take the stock',
    '3 is enough for 2. This change is still inside the transaction.',
    code: ['await db.transaction(', ...update],
    ms: 1300,
  );
  r.pill('o', 'new order for user 7', 227, 116, tone: Tone.active);
  r.step(
    'Add the order',
    'Both changes are ready, but nobody else can see them yet.',
    code: ['INSERT INTO orders(user_id)'],
  );
  r
    ..change('a', y: 222, tone: Tone.good)
    ..change('o', y: 222, tone: Tone.good)
    ..change('stock', label: '1', tone: Tone.good)
    ..change('tx', tone: Tone.plain);
  r.step(
    'Commit both at once',
    'The block finished without an error, so everything is saved.',
    code: ['});'],
    ms: 1300,
  );
  r
    ..paint(['a', 'o', 'stock'], Tone.plain)
    ..change('tx', tone: Tone.active)
    ..pill('a2', 'stock 1 → 0', 79, 116, tone: Tone.active, from: 'stock')
    ..pill('o2', 'order fails', 227, 116, tone: Tone.bad, delay: .5);
  r.step(
    'Next buyer: the order fails',
    'The stock change worked, then something broke.',
    code: ['INSERT INTO orders(user_id)'],
    ms: 1300,
  );
  r
    ..remove('a2', to: 'stock')
    ..remove('o2')
    ..change('stock', tone: Tone.good)
    ..change('tx', tone: Tone.plain);
  r.step(
    'Undo both',
    'The stock is still 1. We never lose a bag to an order that doesn’t exist.',
    ms: 1200,
  );
  return r;
}

DryRun authenticationScene() {
  final r = DryRun(232)
    ..lanes({'b': 'Browser', 's': 'Server', 'm': 'Sessions'});
  final sessions = Sheet(
    r,
    't',
    'sessions',
    ['session', 'user', 'valid until'],
    [70, 50, 84],
    top: 122,
    rows: [
      ['s81', '7', 'tomorrow'],
      ['s54', '9', 'last week'],
    ],
  );
  r.step(
    'Who is asking?',
    'Ada signed in earlier. The server wrote that down and gave the browser a session ID.',
  );
  r.send('cookie: s81', 'b', 's');
  r.step(
    'The browser shows its ID',
    'It sends the cookie with every request. The cookie isn’t the password.',
    code: ["request.headers.get('Cookie')", 'const sessionId ='],
    ms: 1300,
  );
  r.send('find s81', 's', 'm');
  sessions.tone(0, Tone.active);
  r.step(
    'Look it up',
    'The ID means nothing on its own. The server’s own list decides.',
    code: ['return sessions.userFor(sessionId)'],
    ms: 1200,
  );
  sessions.tone(0, Tone.good);
  r.send('user 7', 'm', 's', tone: Tone.good);
  r.step(
    'It’s Ada',
    'The session is in the list and still valid. Now the server knows who is asking.',
    code: ['return sessions.userFor(sessionId)'],
    ms: 1200,
  );
  sessions
    ..tone(0, Tone.plain)
    ..tone(1, Tone.plain)
    ..tone(1, Tone.bad, [2]);
  r.send('s54: too old', 'm', 's', tone: Tone.bad);
  r.step(
    'An old session doesn’t count',
    's54 ended last week, so the answer is “nobody”.',
    code: ['return sessions.userFor(sessionId)'],
    ms: 1200,
  );
  sessions.tone(1, Tone.faded);
  r.send('no cookie', 'b', 's', tone: Tone.bad);
  r.step(
    'No cookie, no user',
    'The server doesn’t guess. The person is asked to sign in.',
    code: ['if (!sessionId) return null'],
    ms: 1200,
  );
  return r;
}

DryRun authorizationScene() {
  final r = DryRun(232)..lanes({'b': 'User 7', 's': 'Server', 'd': 'Database'});
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'user_id', 'status'],
    [50, 70, 80],
    top: 122,
    rows: [
      ['41', '7', 'paid'],
      ['42', '8', 'paid'],
    ],
  );
  const query = ['SELECT id, status FROM orders'];
  r.step(
    'We know who. May they see this?',
    'Being signed in doesn’t mean you can open everything.',
  );
  r.send('GET order 41', 'b', 's');
  r.step(
    'User 7 asks for order 41',
    'The session says this really is user 7.',
    ms: 1200,
  );
  r.send('41 and user 7', 's', 'd');
  orders.tone(0, Tone.good, [0, 1]);
  r.step(
    'Search with both numbers',
    'The order must have this id and belong to this user. Row 41 fits.',
    code: query,
    ms: 1200,
  );
  r.send('200 · order 41', 's', 'b', tone: Tone.good);
  r.step('It’s theirs', 'The server sends the order back.', ms: 1200);
  orders.tone(0, Tone.plain);
  r.send('GET order 42', 'b', 's');
  r.step(
    'Now they try 42',
    'Changing a number in the address is easy. The server must check every time.',
    ms: 1200,
  );
  r.send('42 and user 7', 's', 'd');
  orders
    ..tone(1, Tone.good, [0])
    ..tone(1, Tone.bad, [1]);
  r.step(
    'No row fits both',
    'Order 42 exists, but it belongs to user 8.',
    code: query,
    ms: 1200,
  );
  orders.tone(1, Tone.faded);
  r.send('404 · Not found', 's', 'b', tone: Tone.bad);
  r.step(
    'The reply gives nothing away',
    'It’s the same answer as for an order that doesn’t exist.',
    code: ['if (!order) return Response.json(', "{ error: 'Not found' }"],
    ms: 1200,
  );
  return r;
}

DryRun errorsScene() {
  const wrong = ['quantity is 0', 'out of stock', 'database is down'];
  const replies = [
    '400 INVALID_QUANTITY',
    '409 OUT_OF_STOCK',
    '500 INTERNAL_ERROR',
  ];
  final r = DryRun(230)
    ..text('l', 'what went wrong', 76, 12)
    ..text('rr', 'what the app receives', 248, 12);
  for (final (i, label) in wrong.indexed) {
    r.pill('w$i', label, 76, 42 + i * 42, w: 132, h: 32);
  }
  r.area('log', 'private log, only for the team', 170, 202, 320, 44);
  r.step(
    'Three things can go wrong',
    'If every failure said “Error”, the app couldn’t help the person.',
  );
  void answer(int i, Tone tone) => r.pill(
    'r$i',
    replies[i],
    248,
    42 + i * 42,
    w: 172,
    h: 32,
    tone: tone,
    from: 'w$i',
  );
  r.change('w0', tone: Tone.active);
  answer(0, Tone.active);
  r.step(
    'The person can fix this one',
    'A stable code lets the app point to the quantity box.',
    code: ['// 400 INVALID_QUANTITY'],
    ms: 1200,
  );
  r
    ..change('w0', tone: Tone.plain)
    ..change('r0', tone: Tone.good)
    ..change('w1', tone: Tone.active);
  answer(1, Tone.active);
  r.step(
    'The request was fine, but the shop changed',
    '409 means it clashes with how things are now. The app can offer another product.',
    code: ['// 409 OUT_OF_STOCK'],
    ms: 1200,
  );
  r
    ..change('w1', tone: Tone.plain)
    ..change('r1', tone: Tone.good)
    ..change('w2', tone: Tone.bad)
    ..pill(
      'detail',
      'timeout at orders database, 14:02',
      170,
      202,
      tone: Tone.bad,
      from: 'w2',
    );
  r.step(
    'This one is our problem',
    'The details go to a private log. They could help an attacker, so nobody else sees them.',
    ms: 1300,
  );
  r.change('w2', tone: Tone.plain);
  answer(2, Tone.good);
  r.step(
    'The app gets a plain answer',
    'It can say “Something went wrong. Please try again.”',
    code: ['// 409 OUT_OF_STOCK, 500 INTERNAL_ERROR'],
    ms: 1200,
  );
  r.change('detail', tone: Tone.plain);
  r.step(
    'Always the same shape',
    'The app checks the code. It never has to read an English sentence.',
    code: [
      'function errorResponse(',
      'return Response.json({ error: { code } }',
    ],
  );
  return r;
}

DryRun idempotencyScene() {
  final r = DryRun(232)..lanes({'a': 'App', 's': 'Server'});
  final attempts = Sheet(
    r,
    'k',
    'remembered',
    ['key', 'result'],
    [56, 76],
    left: 14,
    top: 124,
  );
  final orders = Sheet(
    r,
    'o',
    'orders',
    ['id', 'status'],
    [56, 76],
    left: 190,
    top: 124,
  );
  r.send('buy · key abc', 'a', 's');
  r.step(
    'Ada presses Buy',
    'The app adds a key, abc, that belongs to this one purchase.',
    code: ["request.headers.get('Idempotency-Key')"],
    ms: 1300,
  );
  r.change('k.title', tone: Tone.active);
  r.step(
    'Have we seen abc before?',
    'No, the list is empty. This is a new purchase.',
    code: ['const prior = await attempts.find('],
  );
  r.change('k.title', tone: Tone.plain);
  orders.add(['41', 'paid'], from: ['s', 's'], tone: Tone.good);
  attempts.add(['abc', 'order 41'], from: ['s', 's'], tone: Tone.active);
  r.step(
    'Create the order and remember the key',
    'Both are saved together.',
    code: ['const result = await createOrderOnce('],
    ms: 1300,
  );
  orders.tone(0, Tone.plain);
  attempts.tone(0, Tone.plain);
  r
    ..send('order 41', 's', 'a', tone: Tone.bad)
    ..change(r.message, x: 170)
    ..text('lost', 'connection lost', 170, 102, tone: Tone.bad)
    ..change('a', tone: Tone.plain);
  r.step(
    'The reply gets lost',
    'Ada sees an error. She can’t know that the order went through.',
    ms: 1300,
  );
  r
    ..remove('lost')
    ..send('buy · key abc', 'a', 's');
  r.step(
    'The app tries again',
    'It uses the same key, because it’s the same purchase.',
    code: ["request.headers.get('Idempotency-Key')"],
    ms: 1300,
  );
  attempts.tone(0, Tone.active);
  r.step(
    'abc is on the list',
    'The server already has a result, so it doesn’t buy again.',
    code: ['const prior = await attempts.find('],
  );
  attempts.tone(0, Tone.good);
  orders.tone(0, Tone.good);
  r.send('order 41', 's', 'a', tone: Tone.good);
  r.step(
    'Same answer, still one order',
    'Ada is charged once, even though the request was sent twice.',
    code: ['if (prior) return Response.json('],
    ms: 1300,
  );
  return r;
}

DryRun jobsScene() {
  final r = DryRun(236)
    ..lanes({'a': 'App', 's': 'Server', 'w': 'Worker'})
    ..area('db', 'saved orders', 84, 166, 144, 56)
    ..area('q', 'waiting jobs', 256, 166, 144, 56);
  r.send('buy', 'a', 's');
  r.step(
    'An order comes in',
    'Saving it takes a moment. Sending an email can take seconds.',
    ms: 1200,
  );
  r.pill('o', 'order 41', 84, 166, tone: Tone.good, from: 's');
  r.step(
    'Save the order first',
    'This is the important part, so it can’t wait.',
    ms: 1200,
  );
  r.pill('j', 'email receipt', 256, 166, tone: Tone.active, from: 's');
  r.step(
    'Leave a note for later',
    'The email becomes a job in a waiting list.',
    code: ["await jobs.enqueue('send-receipt'"],
    ms: 1200,
  );
  r.send('201 · order 41', 's', 'a', tone: Tone.good);
  r.step(
    'Answer right away',
    'Ada sees her order now. The receipt is marked “pending”.',
    code: ['{ orderId: order.id, receipt:', '{ status: 201 }'],
    ms: 1200,
  );
  r
    ..clearMessage()
    ..change('a', tone: Tone.plain)
    ..change('w', tone: Tone.active)
    ..change('j', x: 268, y: 74)
    ..text(
      'email',
      'email service is busy',
      256,
      214,
      tone: Tone.bad,
      delay: .6,
    );
  r.step(
    'A worker picks it up',
    'It’s a separate program. This time, the email service doesn’t answer.',
    ms: 1300,
  );
  r
    ..change('j', x: 256, y: 166)
    ..change('w', tone: Tone.plain)
    ..text('email', 'try again in a minute', 256, 214);
  r.step(
    'Nothing is lost',
    'The job goes back to the list. The order was never at risk.',
    ms: 1300,
  );
  r
    ..change('j', x: 268, y: 74, tone: Tone.good)
    ..change('w', tone: Tone.good)
    ..text('email', 'receipt sent', 256, 214, tone: Tone.good, delay: .6);
  r.step(
    'The second try works',
    'Ada gets her receipt, and she never had to wait for it.',
    ms: 1300,
  );
  return r;
}

DryRun cacheScene() {
  final r = DryRun(216)
    ..lanes({'s': 'Server', 'c': 'Cache', 'd': 'Database'})
    ..area('box', 'kept in the cache', 170, 156, 250, 50)
    ..text('time', 'reads from the database: 0', 170, 202, tone: Tone.plain);
  r.send('bags?', 's', 'c');
  r.step(
    'Someone opens the bags page',
    'The server checks the cache first, because it’s much faster.',
    code: ['const cached = await cache.get(key)'],
    ms: 1200,
  );
  r.send('bags?', 's', 'd');
  r.text('time', 'reads from the database: 1', 170, 202, tone: Tone.active);
  r.step(
    'Nothing there yet',
    'So it asks the database, which is slower.',
    code: ['await productStore.byCategory(categoryId)'],
    ms: 1300,
  );
  r
    ..clearMessage()
    ..paint(['d'], Tone.plain)
    ..change('c', tone: Tone.active)
    ..pill(
      'e',
      'bags · keep for 60 seconds',
      170,
      156,
      tone: Tone.active,
      from: 'd',
    )
    ..text('time', 'reads from the database: 1', 170, 202, tone: Tone.plain);
  r.step(
    'Keep a copy',
    'The list goes into the cache for 60 seconds.',
    code: ['await cache.set(key, products'],
    ms: 1300,
  );
  r
    ..send('bags', 'c', 's', tone: Tone.good)
    ..change('e', tone: Tone.good);
  r.step(
    'The next visitor',
    'The copy is still fresh, so the answer is instant. The database rests.',
    code: ['if (cached) return cached'],
    ms: 1200,
  );
  r
    ..clearMessage()
    ..change('s', tone: Tone.plain)
    ..change('e', label: 'bags · too old', tone: Tone.bad);
  r.step(
    '60 seconds later',
    'The copy may be out of date, so it’s thrown away.',
    code: ['await cache.set(key, products'],
  );
  r
    ..remove('e')
    ..send('bags?', 's', 'd')
    ..text('time', 'reads from the database: 2', 170, 202, tone: Tone.active);
  r.step(
    'Ask the database again',
    'Short times keep data fresh. Never share one person’s private data this way.',
    code: ['await productStore.byCategory(categoryId)'],
    ms: 1300,
  );
  return r;
}

DryRun pageScene() {
  final r = DryRun(206)..text('t', 'product ids, in order', 170, 12);
  for (var i = 0; i < 8; i++) {
    r.put(Actor('n$i', '${i + 1}', 30 + i * 40, 58, w: 32, h: 36, size: 15));
  }
  double middle(int from, int count) => 30 + (from + (count - 1) / 2) * 40;
  void window(int from, int count) => r.put(
    Actor(
      'win',
      '',
      middle(from, count),
      58,
      w: count * 40 + 2,
      h: 50,
      look: Look.frame,
      tone: Tone.active,
    ),
  );
  void page(int from, int count) {
    for (var i = 0; i < 3; i++) {
      r.remove('p$i');
    }
    for (var i = 0; i < count; i++) {
      r.put(
        Actor(
          'p$i',
          '${from + i + 1}',
          130 + i * 40,
          132,
          w: 32,
          h: 36,
          size: 15,
          tone: Tone.good,
          from: 'n${from + i}',
        ),
      );
    }
  }

  r.step(
    'Too many to send at once',
    'A shop can have thousands of products. We send one small page at a time. Here, a page is 3.',
    code: ['const limit = Math.min('],
  );
  window(0, 4);
  for (var i = 0; i < 4; i++) {
    r.change('n$i', tone: Tone.active);
  }
  r.step(
    'Read one more than we need',
    'We want 3, so we ask for 4. The extra one is only for checking.',
    code: ['[after, limit + 1]'],
    ms: 1200,
  );
  page(0, 3);
  r
    ..text('send', 'send', 70, 132)
    ..text(
      'next',
      'next page starts after 3',
      170,
      182,
      tone: Tone.active,
      delay: .6,
    );
  r.step(
    'Send 3',
    'The 4th exists, so there must be another page. We tell the app where to continue.',
    ms: 1300,
  );
  for (var i = 0; i < 3; i++) {
    r.change('n$i', tone: Tone.faded);
  }
  window(3, 4);
  for (var i = 3; i < 7; i++) {
    r.change('n$i', tone: Tone.active);
  }
  r.step(
    'The app asks for “after 3”',
    'The database jumps straight past 3. It doesn’t count from the start again.',
    code: ["url.searchParams.get('after')", 'WHERE id > ? ORDER BY id LIMIT ?'],
    ms: 1300,
  );
  page(3, 3);
  r.text('next', 'next page starts after 6', 170, 182, tone: Tone.active);
  r.step('Send the next 3', 'The 7th exists, so there is more.', ms: 1300);
  for (var i = 3; i < 6; i++) {
    r.change('n$i', tone: Tone.faded);
  }
  window(6, 2);
  r
    ..paint(['n6', 'n7'], Tone.active)
    ..text('next', 'that was the last page', 170, 182, tone: Tone.good);
  page(6, 2);
  r.step(
    'Only 2 are left',
    'We asked for 4 and got 2. No extra row means no more pages.',
    code: ['WHERE id > ? ORDER BY id LIMIT ?'],
    ms: 1300,
  );
  return r;
}

DryRun testsScene() {
  final r = DryRun(244)
    ..put(const Actor('fn', 'parseQuantity', 170, 84, w: 136, h: 40, size: 14))
    ..text('t', 'the rule: from 1 to 99', 170, 118);
  final board = Sheet(
    r,
    'b',
    'test results',
    ['we send', 'should give', 'gave', ''],
    [66, 86, 60, 40],
    top: 142,
    rows: [
      ['0', 'null', '', ''],
      ['2', '2', '', ''],
    ],
  );
  const zero = ['assert.equal(parseQuantity(0), null)'];
  r.step(
    'Write down what should happen',
    'One value that must be refused, and one that must be accepted.',
    code: ["test('quantity rejects zero'"],
  );
  r
    ..pill(
      'in',
      '0',
      170,
      30,
      tone: Tone.active,
      from: 'b.0.0',
      w: 40,
      h: 32,
      size: 15,
    )
    ..change('fn', tone: Tone.active);
  board.tone(0, Tone.active, [0]);
  r.step(
    'Send 0 through the real code',
    'The test calls the same function the shop uses.',
    code: zero,
    ms: 1200,
  );
  r.remove('in', to: 'fn');
  board
    ..tone(0, Tone.plain)
    ..set(0, 2, 'null', tone: Tone.good)
    ..set(0, 3, '✓', tone: Tone.good);
  r.step(
    'It gave null',
    'That’s what we wrote down, so this check passes.',
    code: zero,
    ms: 1200,
  );
  board
    ..tone(0, Tone.plain, [2])
    ..set(1, 2, '2', tone: Tone.good)
    ..set(1, 3, '✓', tone: Tone.good);
  r.step(
    'It accepts 2 as well',
    'A test that only checks refusals would pass even if everything were refused.',
    code: ['assert.equal(parseQuantity(2), 2)'],
  );
  r
    ..text('t', 'the rule: from 0 to 99', 170, 118, tone: Tone.bad)
    ..change('fn', tone: Tone.bad);
  board
    ..tone(1, Tone.plain, [2])
    ..set(0, 3, '')
    ..set(1, 3, '')
    ..set(0, 2, '')
    ..set(1, 2, '')
    ..tone(0, Tone.plain)
    ..tone(1, Tone.plain);
  r.step(
    'Weeks later, someone slips',
    'A small edit now lets 0 through. It’s easy to miss.',
  );
  board
    ..set(0, 2, '0', tone: Tone.bad)
    ..set(1, 2, '2')
    ..set(0, 3, '×', tone: Tone.bad)
    ..set(1, 3, '✓', tone: Tone.good);
  r.step(
    'The test catches it',
    'It should give null but gave 0. We fix it before any customer sees it.',
    code: zero,
  );
  return r;
}

DryRun observabilityScene() {
  final r = DryRun(254)..lanes({'a': 'App', 's': 'Server', 'd': 'Database'});
  final log = Sheet(
    r,
    'l',
    'log',
    ['requestId', 'event', 'durationMs'],
    [74, 110, 84],
    top: 126,
    rows: [
      ['r1', 'checkout', '120'],
      ['r2', 'checkout', '95'],
    ],
  );
  const write = ['console.info(JSON.stringify({'];
  r.step(
    'The server keeps a diary',
    'Every checkout leaves one line. We can’t watch a live shop any other way.',
    code: write,
  );
  r.send('checkout', 'a', 's');
  r.step(
    'A new request gets its own ID',
    'This one is r3. The clock starts.',
    code: [
      'const started = performance.now()',
      'const requestId = crypto.randomUUID()',
    ],
    ms: 1200,
  );
  r.send('r3: save order', 's', 'd');
  r.step(
    'The ID goes everywhere',
    'Each part of the work carries r3.',
    code: ['return await handleCheckout(request)'],
    ms: 1200,
  );
  r.send('no answer', 'd', 's', tone: Tone.bad);
  r.step(
    'The database doesn’t answer',
    'After 3 seconds, the server gives up.',
    ms: 1200,
  );
  log.add(['r3', 'checkout', '3004'], from: ['s', 's', 's'], tone: Tone.bad);
  r.step(
    'Write it down, even when it fails',
    '“finally” always runs, so failures are logged too. 3004 ms stands out.',
    code: [
      '} finally {',
      "event: 'checkout_request', requestId",
      'durationMs: Math.round(',
    ],
    ms: 1300,
  );
  r.send('500 · code r3', 's', 'a', tone: Tone.bad);
  r.step(
    'The person gets the ID too',
    'They see “Something went wrong. Code r3.” There are no private details in it.',
    ms: 1200,
  );
  log
    ..tone(0, Tone.faded)
    ..tone(1, Tone.faded)
    ..tone(2, Tone.active);
  r.step(
    'Support can find it in seconds',
    'Ada reports r3, and we go straight to the right line.',
    code: write,
  );
  return r;
}

DryRun deployScene() {
  final r = DryRun(262)
    ..pill('users', 'visitors', 170, 18, w: 100, h: 30, size: 14)
    ..put(
      const Actor(
        'v1',
        'version 1',
        86,
        92,
        w: 120,
        h: 40,
        size: 15,
        tone: Tone.good,
      ),
    )
    ..link(const Link('go', 'users', 'v1', arrow: true, tone: Tone.active));
  void check(int i, String label, Tone tone) =>
      r.pill('c$i', label, 254, 144 + i * 34.0, w: 156, tone: tone);
  r.step(
    'Version 1 is running',
    'People are shopping right now. Nothing we do should interrupt them.',
  );
  r.put(
    const Actor(
      'v2',
      'version 2',
      254,
      92,
      w: 120,
      h: 40,
      size: 15,
      tone: Tone.active,
    ),
  );
  check(0, 'settings', Tone.plain);
  check(1, 'database', Tone.plain);
  check(2, 'health', Tone.plain);
  r.step(
    'Start version 2 beside it',
    'Nobody uses it yet. It has three checks to pass first.',
  );
  check(0, 'DATABASE_URL missing', Tone.bad);
  r.change('v2', tone: Tone.bad);
  r.step(
    'A setting is missing',
    'It stops at once and says why. Visitors never notice, because they’re still on version 1.',
    code: ["if (!databaseUrl) throw new Error("],
  );
  check(0, 'settings ✓', Tone.good);
  r.change('v2', tone: Tone.active);
  r.step(
    'Fix it and start again',
    'The address and the port are both valid now.',
    code: ['const databaseUrl =', 'if (!Number.isInteger(port)'],
  );
  check(1, 'database ✓', Tone.good);
  check(2, 'health ✓', Tone.good);
  r.step(
    'Is it really ready?',
    'It can reach the database, and it answers a health check.',
  );
  r
    ..link(const Link('go', 'users', 'v2', arrow: true, tone: Tone.active))
    ..change('v2', tone: Tone.good)
    ..change('v1', tone: Tone.plain);
  r.step(
    'Send visitors to version 2',
    'Version 1 stays ready for a while, just in case.',
    ms: 1300,
  );
  check(2, 'errors rising', Tone.bad);
  r
    ..change('v2', tone: Tone.bad)
    ..change('v1', tone: Tone.good)
    ..link(const Link('go', 'users', 'v1', arrow: true, tone: Tone.active));
  r.step(
    'If errors rise, switch back',
    'Going back takes seconds. Then we can look for the cause calmly.',
    ms: 1300,
  );
  return r;
}
