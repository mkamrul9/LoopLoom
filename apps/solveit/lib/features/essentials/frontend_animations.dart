import 'dart:math' as math;

import '../patterns/dry_run.dart';
import 'course_stage.dart';

// One scene per frontend lesson. They illustrate the lesson's example on a
// simplified page; they do not run it. The `code` parts point at lines of the
// lesson's code.

Actor _block(
  String id,
  String label,
  double x,
  double y,
  double w,
  double h, {
  Tone tone = Tone.plain,
  double size = 13,
  String? from,
  double delay = 0,
}) => Actor(
  id,
  label,
  x,
  y,
  w: w,
  h: h,
  tone: tone,
  size: size,
  from: from,
  delay: delay,
);

DryRun semanticHtmlScene() {
  final r = DryRun(272)
    ..text('l', 'what you see', 92, 10)
    ..text('rr', 'what a screen reader says', 252, 10)
    ..area('page', '', 92, 142, 172, 240);
  void add(
    String id,
    String label,
    double y,
    double h,
    String spoken,
    Tone tone,
  ) {
    r
      ..put(_block(id, label, 92, y, 148, h, tone: tone, size: 14))
      ..pill('say.$id', spoken, 258, y, tone: tone, from: id, w: 152);
  }

  r.step(
    'One page, two ways to use it',
    'Some people look at the page. Others listen to it, so each part needs a clear job.',
    code: ['<main>'],
  );
  add('h1', 'Shop products', 48, 34, 'heading 1', Tone.active);
  r.step(
    'Start with the page’s name',
    'h1 says what this page is about. main marks where the real content begins.',
    code: ['<main>', '<h1>Shop products</h1>'],
    ms: 1200,
  );
  r.paint(['h1', 'say.h1'], Tone.plain);
  add('h2', 'Canvas bag', 100, 34, 'heading 2', Tone.active);
  r.step(
    'Name the product',
    'People can jump from heading to heading, like scanning the page by ear.',
    code: ['<article>', '<h2>Canvas bag</h2>'],
    ms: 1200,
  );
  r.paint(['h2', 'say.h2'], Tone.plain);
  add('a', 'View details', 156, 32, 'link: View details', Tone.active);
  r.step(
    'A link goes somewhere',
    'It opens another page, and it can be shared or opened in a new tab.',
    code: ['<a href='],
    ms: 1200,
  );
  r.paint(['a', 'say.a'], Tone.plain);
  add('b', 'Add to cart', 208, 36, 'button: Add to cart', Tone.good);
  r.step(
    'A button does something',
    'It works with a mouse, a finger or a keyboard, with no extra code.',
    code: ['<button type="button">'],
    ms: 1200,
  );
  r
    ..change('b', tone: Tone.bad)
    ..change('say.b', label: 'Add to cart', tone: Tone.bad);
  r.step(
    'A plain div would look the same',
    'But it would only be read as words. Nobody would know it can be pressed.',
  );
  return r;
}

DryRun cssLayoutScene() {
  final r = DryRun(268);
  void layout(int pixels, Tone tone) {
    const scale = .37;
    final w = pixels * scale;
    final columns = ((pixels + 16) / (256 + 16)).floor();
    final rows = (4 / columns).ceil();
    final cardW = (w - 16 - (columns - 1) * 8) / columns;
    final h = 16 + rows * 40.0 + (rows - 1) * 8;
    r
      ..text('w', 'space: $pixels px', 170, 14, tone: Tone.active, size: 15)
      ..put(Actor('box', '', 170, 30 + h / 2, w: w, h: h, look: Look.frame))
      ..text(
        'fit',
        columns == 1 ? '1 column' : '$columns columns',
        170,
        256,
        tone: Tone.plain,
        size: 15,
      );
    for (var i = 0; i < 4; i++) {
      r.put(
        _block(
          'c$i',
          'bag ${i + 1}',
          170 - w / 2 + 8 + cardW / 2 + (i % columns) * (cardW + 8),
          30 + 8 + 20 + (i ~/ columns) * 48,
          cardW,
          40,
          tone: tone,
        ),
      );
    }
  }

  layout(320, Tone.plain);
  r.step(
    'A narrow space',
    'We tell the grid only two things: a card should be about 256 px or wider, and leave a gap.',
    code: ['display: grid', 'gap: 1rem'],
  );
  r.text(
    'fit',
    '256 + 256 + gap = 528, too wide for 320',
    170,
    256,
    tone: Tone.active,
  );
  r.step(
    'How many fit side by side?',
    'Two cards need 528 px and we have 320. So each card gets a full row.',
    code: ['grid-template-columns: repeat(auto-fit'],
  );
  layout(560, Tone.active);
  r.step(
    'More space: 560 px',
    'Two cards fit now. The other two move to a second row.',
    code: ['grid-template-columns: repeat(auto-fit'],
    ms: 1500,
  );
  layout(860, Tone.active);
  r.step(
    'Even more: 860 px',
    'Three fit. The fourth wraps to the next row.',
    code: ['grid-template-columns: repeat(auto-fit'],
    ms: 1500,
  );
  r.paint([for (var i = 0; i < 4; i++) 'c$i'], Tone.good);
  r.step(
    'The cards stretch to fill the row',
    '1fr shares the leftover space, so there’s no empty strip on the right.',
    code: ['grid-template-columns: repeat(auto-fit'],
  );
  layout(320, Tone.good);
  r.step(
    'And back again',
    'One rule covers every size. We never wrote “3 columns” anywhere.',
    ms: 1500,
  );
  return r;
}

DryRun responsiveScene() {
  final r = DryRun(262);
  void screen(String name, int pixels, double w, bool side, Tone tone) {
    r
      ..text('name', '$name · $pixels px', 170, 14, tone: Tone.active, size: 15)
      ..put(Actor('dev', '', 170, 128, w: w, h: 200, look: Look.frame));
    final left = 170 - w / 2 + 10, inner = w - 20;
    if (side) {
      final bar = inner * .26, main = inner - bar - 10;
      r
        ..put(_block('f', 'filters', left + bar / 2, 128, bar, 180, tone: tone))
        ..put(
          _block(
            'p',
            'products',
            left + bar + 10 + main / 2,
            128,
            main,
            180,
            tone: tone,
            size: 15,
          ),
        );
    } else {
      r
        ..put(_block('f', 'filters', 170, 62, inner, 46, tone: tone))
        ..put(
          _block('p', 'products', 170, 156, inner, 122, tone: tone, size: 15),
        );
    }
  }

  screen('phone', 360, 118, false, Tone.plain);
  r
    ..text('q', 'width set to the real screen', 170, 248)
    ..step(
      'Start with the smallest screen',
      'The meta tag tells the phone to use its real width, not shrink a desktop page.',
      code: ['<meta name="viewport"'],
    );
  r
    ..paint(['f', 'p'], Tone.active)
    ..text('q', 'one column', 170, 248, tone: Tone.active);
  r.step(
    'Filters on top, products below',
    'There’s no room side by side, so things stack. This is the starting rule.',
    code: ['.shell { display: grid; gap: 1rem; }'],
  );
  screen('tablet', 700, 214, false, Tone.active);
  r.text('q', '700 is less than 768: still one column', 170, 248);
  r.step(
    'A tablet is wider',
    'We change the layout at 48rem, which is 768 px. 700 isn’t there yet.',
    code: ['@media (min-width: 48rem)'],
    ms: 1400,
  );
  screen('desktop', 1100, 324, true, Tone.good);
  r.text('q', '1100 is more than 768: two columns', 170, 248, tone: Tone.good);
  r.step(
    'Past 768 px, use the space',
    'The filters move to the side, and the products get the rest.',
    code: [
      '@media (min-width: 48rem)',
      '.shell { grid-template-columns: 14rem minmax(0, 1fr); }',
    ],
    ms: 1600,
  );
  screen('phone', 360, 118, false, Tone.good);
  r.text('q', 'same page, same content', 170, 248);
  r.step(
    'Same HTML everywhere',
    'Nothing is hidden on a phone. Only the arrangement changes.',
    ms: 1500,
  );
  return r;
}

DryRun eventsScene() {
  final r = DryRun(230)
    ..area('page', 'page', 92, 122, 164, 188)
    ..put(_block('btn', 'Add', 92, 72, 110, 44, size: 16))
    ..text('cl', 'items in cart', 92, 134)
    ..put(_block('count', '0', 92, 172, 64, 48, size: 20))
    ..area('mem', 'memory', 258, 122, 144, 188)
    ..text('sl', 'cartCount', 258, 134)
    ..put(_block('state', '0', 258, 172, 64, 48, size: 20));
  r.step(
    'Two places hold the count',
    'One is in memory, and one is on the page. They must always agree.',
    code: ['let cartCount = 0'],
  );
  r
    ..link(const Link('w', 'btn', 'h', arrow: true))
    ..put(
      _block('h', 'on click', 258, 72, 110, 40, size: 14, tone: Tone.active),
    );
  r.step(
    'Listen to the button',
    'We leave instructions: “when Add is clicked, do this”. Nothing runs yet.',
    code: ["add.addEventListener('click'"],
  );
  r
    ..change('btn', tone: Tone.solid)
    ..change('h', tone: Tone.active)
    ..link(const Link('w', 'btn', 'h', arrow: true, tone: Tone.active));
  r.step(
    'Someone clicks Add',
    'The browser calls our instructions.',
    code: ["add.addEventListener('click'"],
  );
  r
    ..change('btn', tone: Tone.plain)
    ..change('state', label: '1', tone: Tone.active)
    ..link(const Link('w', 'btn', 'h', arrow: true));
  r.step(
    'First, change the memory',
    'cartCount goes from 0 to 1. The page still shows 0 for a tiny moment.',
    code: ['cartCount += 1'],
  );
  r
    ..change('h', tone: Tone.plain)
    ..remove('count')
    ..put(
      _block(
        'count1',
        '1',
        92,
        172,
        64,
        48,
        size: 20,
        tone: Tone.good,
        from: 'state',
      ),
    );
  r.step(
    'Then show it',
    'We copy the new number onto the page. They agree again.',
    code: ['count.textContent = String(cartCount)'],
    ms: 1300,
  );
  r
    ..change('btn', tone: Tone.solid)
    ..change('h', tone: Tone.active)
    ..change('state', label: '2', tone: Tone.active)
    ..change('count1', label: '2');
  r.step(
    'Another click, same path',
    'Click, change the memory, show it. One direction every time is easy to follow.',
    code: ['cartCount += 1', 'count.textContent = String(cartCount)'],
  );
  return r;
}

DryRun formsScene() {
  final r = DryRun(278)
    ..area('page', 'shipping form', 170, 120, 270, 196)
    ..text('el', 'Email', 66, 46)
    ..put(_block('e', '', 170, 70, 240, 30, size: 14))
    ..text('pl', 'Postcode', 76, 102)
    ..put(_block('p', '', 170, 126, 240, 30, size: 14))
    ..put(_block('b', 'Continue', 170, 184, 120, 36, size: 15));
  r.step(
    'Every box has a label',
    'Tapping the word “Email” also selects its box. Screen readers say it aloud.',
    code: ['<label for="email">', '<label for="postcode">'],
  );
  r.change('e', label: 'ada@example.com', tone: Tone.active);
  r.step(
    'Ada types her email',
    'type="email" gives phones a keyboard with @ on it.',
    code: ['<input id="email"'],
  );
  r
    ..change('e', tone: Tone.plain)
    ..change('b', tone: Tone.solid);
  r.step(
    'She presses Continue too early',
    'The postcode is still empty.',
    code: ['<button type="submit">'],
  );
  r
    ..change('b', tone: Tone.plain)
    ..change('e', tone: Tone.good)
    ..change('p', tone: Tone.bad)
    ..text('msg', 'Please fill in this field', 170, 152, tone: Tone.bad);
  r.step(
    'The browser points to the problem',
    'Because it’s “required”, the form isn’t sent. The cursor jumps to the empty box.',
    code: ['<input id="postcode"'],
  );
  r
    ..remove('msg')
    ..change('p', label: 'AB1 2CD', tone: Tone.good);
  r.step(
    'She fills it in',
    'Her email is still there. Never make people type things twice.',
    code: ['<input id="postcode"'],
  );
  r
    ..change('b', tone: Tone.good)
    ..pill(
      'd1',
      'email: ada@example.com',
      100,
      254,
      tone: Tone.good,
      from: 'e',
      w: 178,
    )
    ..pill(
      'd2',
      'postcode: AB1 2CD',
      266,
      254,
      tone: Tone.good,
      from: 'p',
      w: 140,
    );
  r.step(
    'Now it’s sent',
    'Each value travels under its name. The server still checks everything again.',
    code: ['<form id="shipping">', '<button type="submit">'],
    ms: 1400,
  );
  return r;
}

DryRun fetchScene() {
  final r = DryRun(238)
    ..lanes({'p': 'Page', 's': 'Server'})
    ..area('list', 'product list on the page', 170, 178, 300, 92);
  r
    ..send('GET /api/products', 'p', 's')
    ..text('state', 'loading…', 170, 178, tone: Tone.active, size: 15);
  r.step(
    'Ask for the products',
    'The answer takes time. “await” pauses this function, but the page keeps working.',
    code: ["await fetch('/api/products')"],
    ms: 1300,
  );
  r.send('200 + text', 's', 'p');
  r.step(
    'A response arrives',
    'It has a status and a body. The body is still only text.',
    code: ["await fetch('/api/products')"],
    ms: 1300,
  );
  r.change(r.message, tone: Tone.good);
  r.step(
    'Check before you use it',
    'response.ok is true for any 2xx status.',
    code: ['if (!response.ok) throw'],
  );
  r.remove('state');
  for (final (i, name) in ['Canvas bag', 'Tote bag'].indexed) {
    r.put(
      _block(
        'c$i',
        name,
        102 + i * 136,
        178,
        122,
        44,
        tone: Tone.good,
        size: 14,
        from: r.message,
        delay: i * .2,
      ),
    );
  }
  r.step(
    'Turn the text into data',
    'Now we have real products to show.',
    code: ['return response.json()'],
    ms: 1400,
  );
  r
    ..remove('c0')
    ..remove('c1')
    ..text('state', 'loading…', 170, 178, tone: Tone.active, size: 15)
    ..send('500', 's', 'p', tone: Tone.bad);
  r.step(
    'Another day, the server fails',
    'Surprise: fetch doesn’t treat this as an error. A reply did arrive, after all.',
    code: ["await fetch('/api/products')"],
    ms: 1300,
  );
  r.text(
    'state',
    'Could not load products',
    170,
    178,
    tone: Tone.bad,
    size: 15,
  );
  r.step(
    'Our check catches it',
    'We throw an error ourselves, so the page can show a message and a retry button.',
    code: ['if (!response.ok) throw'],
  );
  return r;
}

DryRun asyncStatesScene() {
  final r = DryRun(248)
    ..text('sl', 'kind', 88, 20)
    ..put(
      _block('kind', 'loading', 170, 20, 116, 32, tone: Tone.active, size: 15),
    )
    ..area('page', 'what the person sees', 170, 156, 280, 164);
  void clear() {
    for (final id in ['a', 'b', 'c', 'msg', 'more', 'btn']) {
      r.remove(id);
    }
  }

  for (final (i, id) in ['a', 'b', 'c'].indexed) {
    r.put(_block(id, '', 170, 104 + i * 50, 240, 38));
  }
  r.step(
    'Loading',
    'Grey shapes say “something is coming”. An empty page would look broken.',
    code: ["{ kind: 'loading' }"],
  );
  r.change('kind', label: 'ready', tone: Tone.good);
  for (final (id, name) in [
    ('a', 'Canvas bag'),
    ('b', 'Tote bag'),
    ('c', 'Backpack'),
  ]) {
    r.change(id, label: name, tone: Tone.good);
  }
  r.step(
    'Ready',
    'The products take the place of the shapes, so nothing jumps.',
    code: ["{ kind: 'ready'"],
    ms: 1200,
  );
  clear();
  r
    ..change('kind', label: 'empty', tone: Tone.active)
    ..text('msg', 'No bags match “green”', 170, 136, tone: Tone.plain, size: 16)
    ..put(_block('btn', 'Clear filters', 170, 182, 124, 38, size: 14));
  r.step(
    'Empty',
    'The request worked, but there’s nothing to show. Say so, and offer a way out.',
    code: ["{ kind: 'empty' }"],
  );
  clear();
  r
    ..change('kind', label: 'error', tone: Tone.bad)
    ..text(
      'msg',
      'We couldn’t load the bags',
      170,
      136,
      tone: Tone.bad,
      size: 16,
    )
    ..put(_block('btn2', 'Try again', 170, 182, 124, 38, size: 14));
  r.step(
    'Error',
    'Use plain words, and let the person try again.',
    code: ["{ kind: 'error'"],
  );
  r.change('btn2', tone: Tone.solid);
  r.step('They press “Try again”', 'The page doesn’t need to be reloaded.');
  r.remove('btn2');
  clear();
  r.change('kind', label: 'loading', tone: Tone.active);
  for (final (i, id) in ['a', 'b', 'c'].indexed) {
    r.put(_block(id, '', 170, 104 + i * 50, 240, 38));
  }
  r.step(
    'Always in exactly one state',
    'One value decides what is shown, so “loading” and “error” can never appear together.',
    code: ['type CatalogState ='],
  );
  return r;
}

DryRun routingScene() {
  final r = DryRun(260)
    ..put(_block('url', '/products', 170, 22, 312, 32, size: 14))
    ..area('page', 'page', 110, 158, 192, 176)
    ..area('hist', 'history', 274, 158, 120, 176);
  const bags = ['Canvas bag', 'Tote bag'], rest = ['Notebook', 'Pen'];
  void list(List<String> names, Tone tone) {
    for (final name in [...bags, ...rest]) {
      if (!names.contains(name)) r.remove('i.$name');
    }
    for (final (i, name) in names.indexed) {
      r.put(
        _block(
          'i.$name',
          name,
          110,
          96 + i * 41,
          164,
          34,
          tone: tone,
          size: 14,
        ),
      );
    }
  }

  void history(int count, int at) {
    const labels = ['all', 'bags', 'bag 12'];
    for (var i = 0; i < 3; i++) {
      if (i >= count) {
        r.remove('h$i');
      } else {
        r.put(
          _block(
            'h$i',
            labels[i],
            274,
            220 - i * 44,
            96,
            34,
            size: 14,
            tone: i == at
                ? Tone.active
                : i > at
                ? Tone.faded
                : Tone.plain,
          ),
        );
      }
    }
  }

  list([...bags, ...rest], Tone.plain);
  history(1, 0);
  r.step(
    'The address describes the page',
    'There’s no filter in it, so we show everything.',
    code: [
      'const url = new URL(window.location.href)',
      "url.searchParams.get('category')",
    ],
  );
  r.change('url', label: '/products?category=bags', tone: Tone.active);
  list(bags, Tone.active);
  history(2, 1);
  r.step(
    'Choose “bags”',
    'We put the choice in the address. The page reads it and shows only bags.',
    code: ["url.searchParams.get('category')"],
    ms: 1300,
  );
  r.change('url', label: '/products/12');
  for (final name in bags) {
    r.remove('i.$name');
  }
  r.put(
    _block(
      'detail',
      'Canvas bag',
      110,
      126,
      164,
      94,
      tone: Tone.active,
      size: 17,
      from: 'i.Canvas bag',
    ),
  );
  history(3, 2);
  r.step(
    'Open one bag',
    'The number in the path says which product to show.',
    code: ['const productPath = url.pathname.match('],
    ms: 1300,
  );
  r
    ..remove('detail')
    ..change('url', label: '/products?category=bags');
  list(bags, Tone.active);
  history(3, 1);
  r.step(
    'Press Back',
    'The old address returns, and so does the filter. Nobody has to choose it again.',
    code: ["url.searchParams.get('category')"],
    ms: 1300,
  );
  r.change('url', tone: Tone.good);
  list(bags, Tone.good);
  r.step(
    'Send this address to a friend',
    'They see the same bags. If the filter lived only in memory, they’d see everything.',
  );
  return r;
}

DryRun componentsScene() {
  final r = DryRun(268)
    ..put(_block('list', 'Product page', 170, 26, 300, 40, size: 15))
    ..text('cart', 'cart: empty', 170, 62, tone: Tone.plain, size: 14);
  void card(int i, String name, String price, Tone tone) {
    final x = 92 + i * 156.0;
    r
      ..put(
        Actor(
          'card$i',
          '',
          x,
          194,
          w: 140,
          h: 130,
          look: Look.frame,
          tone: tone,
        ),
      )
      ..text('n$i', name, x, 152, tone: Tone.plain, size: 15)
      ..text('p$i', price, x, 178, tone: Tone.plain, size: 14)
      ..put(_block('b$i', 'Add', x, 222, 84, 34, size: 14));
  }

  r.step(
    'The page owns the data',
    'It knows the products and the cart. We don’t want to write each card by hand.',
  );
  card(0, '', '', Tone.active);
  r
    ..pill(
      'd0',
      'id 12 · Canvas bag · 1900',
      100,
      100,
      tone: Tone.active,
      from: 'list',
      w: 182,
    )
    ..change('list', tone: Tone.active);
  r.step(
    'Hand one product to a card',
    'These inputs are called props. The card can read them, but not change them.',
    code: ['type ProductCardProps = {', 'product: { id: number'],
    ms: 1300,
  );
  r.remove('d0', to: 'n0');
  card(0, 'Canvas bag', '19.00', Tone.good);
  r.change('list', tone: Tone.plain);
  r.step(
    'The card shows it',
    '1900 cents becomes 19.00 in one shared function, so every price looks the same.',
    code: [
      'function formatPrice(cents: number)',
      'return (cents / 100).toFixed(2)',
    ],
    ms: 1300,
  );
  card(0, 'Canvas bag', '19.00', Tone.plain);
  card(1, 'Tote bag', '12.50', Tone.good);
  r.step(
    'Use the same card again',
    'We only change the product. A fix to the card fixes every card.',
    code: ['type ProductCardProps = {'],
  );
  card(1, 'Tote bag', '12.50', Tone.plain);
  r
    ..change('b0', tone: Tone.solid)
    ..pill('up', 'onAdd(12)', 92, 100, tone: Tone.active, from: 'b0');
  r.step(
    'Someone presses Add',
    'The card doesn’t touch the cart. It only reports: “12 was chosen”.',
    code: ['onAdd: (id: number) => void'],
    ms: 1300,
  );
  r
    ..remove('up', to: 'cart')
    ..change('b0', tone: Tone.plain)
    ..change('list', tone: Tone.good)
    ..text('cart', 'cart: 1 Canvas bag', 170, 62, tone: Tone.good, size: 14);
  r.step(
    'The page updates the cart',
    'Data goes down, and events come up. You always know where to look.',
    ms: 1200,
  );
  return r;
}

DryRun keyboardScene() {
  final r = DryRun(248)
    ..put(_block('k', 'Tab', 170, 24, 84, 36, size: 15))
    ..area('page', 'page', 170, 152, 300, 176)
    ..put(_block('home', 'Home', 76, 98, 82, 36, size: 14))
    ..put(_block('search', 'Search', 170, 98, 82, 36, size: 14))
    ..put(_block('open', 'Open cart', 264, 98, 84, 36, size: 14));
  // A new ring when the cart opens or closes, so it is drawn on top of it.
  void focus(String id, {String ring = 'ring', String? from}) {
    final at = r.actor(id);
    r.put(
      Actor(
        ring,
        '',
        from: from,
        at.x,
        at.y,
        w: at.w + 12,
        h: at.h + 12,
        look: Look.frame,
        tone: Tone.active,
      ),
    );
  }

  void press(String key) => r.change('k', label: key, tone: Tone.solid);

  r.step(
    'Put the mouse away',
    'Many people use only a keyboard. Everything must be reachable with it.',
  );
  press('Tab');
  focus('home');
  r.step(
    'Tab moves the focus',
    'The outline shows where you are. Without it, you’d be lost.',
    code: ['button:focus-visible'],
  );
  focus('open');
  r.step(
    'Tab, Tab',
    'Focus follows the order in the HTML until it reaches “Open cart”.',
    code: ['<button type="button" id="open-cart">'],
    ms: 1300,
  );
  press('Enter');
  r
    ..paint(['home', 'search', 'open'], Tone.faded)
    ..put(
      const Actor(
        'dlg',
        '',
        170,
        184,
        w: 230,
        h: 96,
        look: Look.frame,
        from: 'open',
      ),
    )
    ..text(
      'dt',
      'Your cart is empty',
      170,
      162,
      tone: Tone.plain,
      size: 14,
      delay: .6,
    )
    ..put(_block('close', 'Close', 170, 200, 84, 34, size: 14, delay: .6));
  r.remove('ring');
  focus('close', ring: 'ring2', from: 'ring');
  r.step(
    'Enter opens the cart',
    'A real button does this for free. Focus moves into the cart, not behind it.',
    code: ['<button type="button" id="open-cart">'],
    ms: 1400,
  );
  press('Esc');
  r
    ..remove('dlg', to: 'open')
    ..remove('dt')
    ..remove('close')
    ..remove('ring2')
    ..paint(['home', 'search', 'open'], Tone.plain);
  focus('open', from: 'ring2');
  r.step(
    'Closing brings you back',
    'Focus returns to the button you started from, not to the top of the page.',
    ms: 1300,
  );
  return r;
}

DryRun designSystemScene() {
  final r = DryRun(262)
    ..text('t1', 'tokens', 80, 10)
    ..text('t2', 'parts of the page', 252, 10);
  const names = ['--surface', '--text', '--accent'];
  const parts = ['card', 'title', 'button'];
  void values(List<String> values, Tone tone) {
    for (final (i, value) in values.indexed) {
      r.put(
        _block('v$i', value, 80, 66 + i * 72, 120, 32, tone: tone, size: 14),
      );
    }
  }

  for (final (i, name) in names.indexed) {
    r.text('n$i', name, 80, 40 + i * 72, tone: Tone.plain);
  }
  values(['light paper', 'dark grey', 'brown'], Tone.active);
  r.step(
    'Give each colour a job',
    'We name them after what they do, such as “surface”, not after how they look.',
    code: ['--surface: #f7f3ef', '--text: #25292b', '--accent: #914b36'],
  );
  values(['light paper', 'dark grey', 'brown'], Tone.plain);
  for (final (i, part) in parts.indexed) {
    r
      ..put(
        _block(
          'p$i',
          part,
          252,
          66 + i * 72,
          120,
          40,
          tone: Tone.good,
          size: 15,
          delay: i * .15,
        ),
      )
      ..link(Link('l$i', 'v$i', 'p$i', arrow: true));
  }
  r.step(
    'Each part asks for a job',
    'The card says “use the surface colour”. It doesn’t know which colour that is.',
    code: ['.card { background: var(--surface)'],
    ms: 1300,
  );
  r
    ..paint(['p0', 'p1', 'p2'], Tone.plain)
    ..put(
      _block('v2', 'dark red', 80, 210, 120, 32, tone: Tone.active, size: 14),
    )
    ..change('p2', tone: Tone.active)
    ..link(const Link('l2', 'v2', 'p2', arrow: true, tone: Tone.active));
  r.step(
    'Change the brand colour',
    'We edit one line. Every button in the shop follows.',
    code: ['--accent: #914b36'],
    ms: 1200,
  );
  values(['near black', 'near white', 'light red'], Tone.active);
  for (var i = 0; i < 3; i++) {
    r
      ..change('p$i', tone: Tone.active)
      ..link(Link('l$i', 'v$i', 'p$i', arrow: true, tone: Tone.active));
  }
  r.step(
    'Dark mode swaps the values',
    'The names stay the same, so no part of the page needs new code.',
    ms: 1200,
  );
  r.paint(['v0', 'v1', 'p0', 'p1', 'p2', 'v2'], Tone.good);
  r.step(
    'Change them in pairs',
    'Text and surface belong together. Check that they’re still easy to read.',
    code: ['.card { background: var(--surface)'],
  );
  return r;
}

DryRun frontendTestingScene() {
  final r = DryRun(248)
    ..area('page', 'a real browser', 170, 92, 300, 128)
    ..text('empty', 'blank page', 170, 92)
    ..text('t', 'test result', 170, 184);
  const click = ["page.getByRole('button', { name: 'Add to cart' })"];
  const expect = ["expect(page.getByRole('status'))"];
  r.pill('res', 'not run yet', 170, 214, w: 230, h: 34, size: 14);
  r.step(
    'The test acts like a customer',
    'It opens a browser and only uses what a person could see.',
  );
  r
    ..remove('empty')
    ..text('name', 'Canvas bag', 96, 70, tone: Tone.plain, size: 15)
    ..put(_block('btn', 'Add to cart', 240, 70, 112, 38, size: 14))
    ..put(_block('status', 'Cart is empty', 170, 126, 252, 32, size: 14))
    ..change('res', label: 'running…', tone: Tone.active);
  r.step(
    'Open the page',
    'The products appear.',
    code: ["await page.goto('/products')"],
    ms: 1200,
  );
  r.change('btn', tone: Tone.solid);
  r.step(
    'Find “Add to cart” and press it',
    'The test looks for a button by its name, just as a person does.',
    code: click,
  );
  r
    ..change('btn', tone: Tone.plain)
    ..change('status', label: '1 item in cart', tone: Tone.active);
  r.step('The page changes', 'The status line now shows 1 item.');
  r
    ..change('status', tone: Tone.good)
    ..change('res', label: 'passed ✓', tone: Tone.good);
  r.step(
    'Is that what we expected?',
    'Yes, the words match exactly. The test passes.',
    code: expect,
  );
  r
    ..change('btn', tone: Tone.bad)
    ..change('status', label: 'Cart is empty', tone: Tone.bad)
    ..change('res', label: 'failed: still “Cart is empty”', tone: Tone.bad);
  r.step(
    'Later, someone breaks the button',
    'It looks fine, but pressing it does nothing. The test tells us before customers do.',
    code: expect,
  );
  return r;
}

DryRun performanceScene() {
  final r = DryRun(276)
    ..put(const Actor('screen', '', 122, 96, w: 200, h: 156, look: Look.frame))
    ..text('here', 'on screen', 268, 128, tone: Tone.plain)
    ..text('below', 'further down the page', 122, 196)
    ..text('dl', 'downloaded', 284, 30)
    ..put(_block('kb', '12 KB', 284, 58, 84, 38, size: 15, tone: Tone.active))
    ..text('h', 'Shop products', 122, 50, tone: Tone.active, size: 16);
  void pictures(String id, double y, double h, String label, Tone tone) {
    for (var i = 0; i < 2; i++) {
      r.put(_block('$id$i', label, 78 + i * 88.0, y, 76, h, tone: tone));
    }
  }

  r.step(
    'Words come first',
    'The HTML is small. People can start reading before any picture arrives.',
  );
  r.change('h', tone: Tone.plain);
  pictures('i', 118, 76, '', Tone.plain);
  pictures('j', 238, 56, '', Tone.faded);
  r.step(
    'Save a place for each picture',
    'We gave the width and height, so the browser knows how much room to keep. Nothing will jump.',
    code: ['width="480" height="480"'],
  );
  pictures('i', 118, 76, 'photo', Tone.good);
  r.change('kb', label: '72 KB');
  r.step(
    'Load what people can see',
    'A 480 px file is big enough here. A huge original would only waste time.',
    code: ['src="bag-480.webp"'],
    ms: 1200,
  );
  r.change('kb', tone: Tone.good);
  pictures('j', 238, 56, 'waiting', Tone.faded);
  r.step(
    'The rest can wait',
    'These pictures are off the screen, so “lazy” holds them back.',
    code: ['loading="lazy"'],
  );
  r
    ..change('screen', y: 194)
    ..change('here', y: 214)
    ..change('h', tone: Tone.faded)
    ..remove('below')
    ..change('kb', label: '132 KB', tone: Tone.active);
  pictures('j', 238, 56, 'photo', Tone.good);
  r.step(
    'Load them when they’re needed',
    'Ada scrolls down, and only now are they downloaded. If she had left, we’d have saved that.',
    code: ['loading="lazy"'],
    ms: 1500,
  );
  return r;
}

DryRun securityScene() {
  final r = DryRun(256)
    ..text('t', 'product name sent by a stranger', 170, 12)
    ..put(
      _block(
        'name',
        'Bag <img src=x onerror=steal()>',
        170,
        42,
        264,
        36,
        size: 14,
        tone: Tone.active,
      ),
    );
  r.step(
    'Someone sends a strange name',
    'It has code hidden inside it. Our shop will show this name to other people.',
  );
  r
    ..area('bad', 'innerHTML', 88, 168, 156, 150)
    ..put(_block('b1', 'Bag', 88, 124, 124, 32, from: 'name', size: 14))
    ..put(
      _block(
        'b2',
        'broken picture',
        88,
        170,
        124,
        32,
        tone: Tone.bad,
        from: 'name',
      ),
    );
  r.step(
    'The unsafe way',
    'innerHTML reads the name as HTML. The browser sees a picture tag and builds it.',
    ms: 1300,
  );
  r.text('run', 'steal() runs', 88, 216, tone: Tone.bad, size: 15);
  r.step(
    'Now a name has become code',
    'The picture can’t load, so its “onerror” code runs. It could act as the visitor.',
  );
  r
    ..paint(['b1', 'b2', 'bad', 'run', 'bad.title'], Tone.faded)
    ..area('good', 'textContent', 252, 168, 156, 150)
    ..put(_block('h2', '', 252, 146, 136, 64, tone: Tone.active));
  r.step(
    'The safe way',
    'We make the heading ourselves. It’s empty for now.',
    code: ["document.createElement('h2')"],
  );
  r
    ..change('h2', tone: Tone.good)
    ..text('s1', 'Bag <img src=x', 252, 136, tone: Tone.plain, delay: .5)
    ..text('s2', 'onerror=steal()>', 252, 156, tone: Tone.plain, delay: .5)
    ..text(
      'ok',
      'only letters',
      252,
      216,
      tone: Tone.good,
      size: 15,
      delay: .5,
    );
  r.step(
    'Put the name in as text',
    'The browser shows every character. It looks odd, but it can’t do anything.',
    code: ['title.textContent = product.name'],
    ms: 1200,
  );
  r.change('good', tone: Tone.good);
  r.step(
    'Add it to the card',
    'Treat everything that comes from outside as text, unless you have a good reason not to.',
    code: ['card.append(title)'],
  );
  return r;
}

DryRun offlineScene() {
  final r = DryRun(252)
    ..lanes({'p': 'Phone', 's': 'Server'})
    ..area('page', 'on the screen', 170, 176, 300, 126)
    ..put(_block('bar', 'Online', 170, 136, 270, 28, tone: Tone.good));
  void items(String price, Tone tone, {String? from}) {
    r
      ..put(
        _block(
          'i0',
          'Canvas bag · $price',
          170,
          172,
          270,
          28,
          tone: tone,
          from: from,
        ),
      )
      ..put(_block('b', 'Buy', 170, 212, 90, 32, size: 14));
  }

  r.send('products', 's', 'p');
  items('19.00', Tone.good, from: 's');
  r.step(
    'Connected',
    'The phone shows the products and keeps a copy.',
    ms: 1300,
  );
  r
    ..clearMessage()
    ..unlink('lane.p.s')
    ..change('p', tone: Tone.plain)
    ..change('s', tone: Tone.faded)
    ..change('bar', label: 'Offline', tone: Tone.bad);
  r.step(
    'The train enters a tunnel',
    'The connection drops, and the browser tells our page.',
    code: ["window.addEventListener('offline'"],
  );
  r.change('bar', label: 'Offline · showing saved data', tone: Tone.active);
  items('19.00', Tone.plain);
  r.step(
    'Show the copy, and be honest',
    'Ada can keep browsing. The message warns her that prices may be old.',
    code: ["window.addEventListener('offline'"],
  );
  r
    ..change('b', tone: Tone.solid)
    ..pill('try', 'order', 170, 74, tone: Tone.bad, from: 'b');
  r.step('She presses Buy', 'The order can’t reach the server.', ms: 1200);
  r
    ..remove('try')
    ..change('b', label: 'Not sent', tone: Tone.bad);
  r.step(
    'Never pretend it worked',
    'Only the server can confirm an order. We say “Not sent. Try again when you’re online.”',
  );
  r
    ..link(const Link('lane.p.s', 'p', 's'))
    ..change('bar', label: 'Online', tone: Tone.good)
    ..send('products', 's', 'p');
  items('21.00', Tone.good);
  r.step(
    'Back online',
    'The page refreshes itself. The price had changed, so it’s good that we checked.',
    code: ["window.addEventListener('online'"],
    ms: 1300,
  );
  return r;
}

DryRun releaseScene() {
  final r = DryRun(236);
  const stages = ['Build', 'Check', 'Live', 'Watch'];
  double x(int i) => 46 + i * 82.7;
  for (final (i, name) in stages.indexed) {
    r.put(_block('s$i', name, x(i), 34, 62, 40, size: 15));
    if (i > 0) r.link(Link('l$i', 's${i - 1}', 's$i', arrow: true));
  }
  void at(int stage, String label, Tone tone) {
    r.pill('v', label, x(stage), 90, w: 70, h: 32, size: 14, tone: tone);
    for (var i = 0; i < 4; i++) {
      r.change(
        's$i',
        tone: i == stage
            ? tone
            : i < stage
            ? Tone.good
            : Tone.plain,
      );
    }
  }

  void say(String text, [Tone tone = Tone.plain]) =>
      r.text('say', text, 170, 176, tone: tone, size: 15);
  r.put(
    Actor(
      'note',
      '',
      170,
      176,
      w: math.min(320, DryRun.width),
      h: 56,
      look: Look.frame,
    ),
  );
  at(0, 'v2', Tone.active);
  say('code becomes files for the browser');
  r.step(
    'Build version 2',
    'We test the built files, because those are what people really get.',
  );
  at(1, 'v2', Tone.bad);
  say('/products/12 opens a blank page', Tone.bad);
  r.step(
    'Check it, not only from the home page',
    'Opening a product address directly fails. People share these links all the time.',
    ms: 1200,
  );
  at(0, 'v2', Tone.active);
  say('fix it, then build again');
  r.step(
    'Go back and fix it',
    'This is a cheap moment to find a problem.',
    ms: 1200,
  );
  at(1, 'v2', Tone.active);
  say('links ✓   phone ✓   keyboard ✓', Tone.good);
  r.step(
    'Check again',
    'We also try it on a real phone, with a finger and a slow connection.',
    ms: 1200,
  );
  at(2, 'v2', Tone.good);
  say('people are using version 2', Tone.good);
  r.step('Go live', 'The new files are published.', ms: 1200);
  at(3, 'v2', Tone.active);
  say('GET /api/health → 503', Tone.bad);
  r.step(
    'Keep watching',
    'The page asks if the service is well. This time, it isn’t.',
    code: ["await fetch('/api/health')"],
    ms: 1200,
  );
  say('Service temporarily unavailable', Tone.active);
  r.step(
    'Tell people what’s happening',
    'A clear message is better than a page that does nothing.',
    code: ['if (!response.ok) showStatus('],
  );
  return r;
}
