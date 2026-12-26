import 'dart:math' as math;

import '../patterns/dry_run.dart';

/// Building blocks the course animations share.
extension CourseStage on DryRun {
  /// A label in a box that is wide enough for its text and stays on stage.
  void pill(
    String id,
    String label,
    double x,
    double y, {
    Tone tone = Tone.plain,
    String? from,
    double delay = 0,
    double size = 13,
    double? w,
    double h = 28,
  }) {
    final wide = w ?? math.max(30.0, 18 + label.length * size * .57);
    put(
      Actor(
        id,
        label,
        x.clamp(wide / 2 + 3, DryRun.width - wide / 2 - 3),
        y,
        w: wide,
        h: h,
        tone: tone,
        size: size,
        from: from,
        delay: delay,
      ),
    );
  }

  /// An outlined area with a title above it.
  void area(
    String id,
    String title,
    double x,
    double y,
    double w,
    double h, {
    Tone tone = Tone.plain,
  }) {
    put(Actor(id, '', x, y, w: w, h: h, look: Look.frame, tone: tone));
    if (title.isNotEmpty) text('$id.title', title, x, y - h / 2 - 10);
  }

  /// The machines taking part, side by side and joined by lines.
  void lanes(Map<String, String> names, {double y = 26}) {
    final gap = DryRun.width / names.length;
    final w = math.min(100.0, gap - 14);
    String? before;
    for (final (i, MapEntry(key: id, value: label)) in names.entries.indexed) {
      put(
        Actor(
          id,
          label,
          gap * (i + .5),
          y,
          w: w,
          h: 38,
          size: names.length > 3 ? 13 : 14,
        ),
      );
      if (before != null) link(Link('lane.$before.$id', before, id));
      before = id;
    }
    _lanes[this] = names.keys.toList();
  }

  /// Sends a message from one machine to another. It lands below the receiver
  /// and replaces the previous message.
  void send(
    String label,
    String from,
    String to, {
    Tone tone = Tone.active,
    double drop = 48,
  }) {
    final spare = has('msg.a') ? 'msg.b' : 'msg.a';
    clearMessage();
    pill(spare, label, actor(to).x, actor(to).y + drop, tone: tone, from: from);
    for (final id in _lanes[this]!) {
      if (has(id)) change(id, tone: id == to ? Tone.active : Tone.plain);
    }
  }

  void clearMessage() {
    remove('msg.a');
    remove('msg.b');
  }

  /// The message on stage now.
  String get message => has('msg.a') ? 'msg.a' : 'msg.b';
}

final _lanes = Expando<List<String>>();

/// A small database table whose rows and cells can move on their own.
class Sheet {
  Sheet(
    this.run,
    this.id,
    String title,
    List<String> columns,
    this.widths, {
    double? left,
    required this.top,
    List<List<String>> rows = const [],
  }) {
    final total = widths.reduce((a, b) => a + b) + _gap * (widths.length - 1);
    this.left = left ?? (DryRun.width - total) / 2;
    run.text(
      '$id.title',
      title,
      this.left + total / 2,
      top + 7,
      tone: Tone.plain,
    );
    for (final (c, name) in columns.indexed) {
      run.text('$id.head$c', name, _x(c), top + 25, size: 11.5);
    }
    for (final row in rows) {
      add(row);
    }
  }

  static const _gap = 3.0, _rowHeight = 29.0;
  final DryRun run;
  final String id;
  final List<double> widths;
  final double top;
  late final double left;
  var _rows = 0;

  double _x(int column) {
    var x = left;
    for (var c = 0; c < column; c++) {
      x += widths[c] + _gap;
    }
    return x + widths[column] / 2;
  }

  double _y(int slot) => top + 47 + slot * _rowHeight;

  String cell(int row, int column) => '$id.$row.$column';
  List<String> row(int row) => [
    for (var c = 0; c < widths.length; c++) cell(row, c),
  ];

  /// Adds a row. Cells named in [from] fly in from there.
  void add(
    List<String> values, {
    List<String?>? from,
    Tone tone = Tone.plain,
    double delay = 0,
    int? slot,
  }) {
    for (final (c, value) in values.indexed) {
      run.put(
        Actor(
          cell(_rows, c),
          value,
          _x(c),
          _y(slot ?? _rows),
          w: widths[c],
          h: 26,
          size: 13,
          tone: tone,
          from: from?[c],
          delay: delay,
        ),
      );
    }
    _rows++;
  }

  void tone(int row, Tone tone, [List<int>? columns]) {
    for (var c = 0; c < widths.length; c++) {
      if (columns == null || columns.contains(c)) {
        run.change(cell(row, c), tone: tone);
      }
    }
  }

  void all(Tone value) {
    for (var row = 0; row < _rows; row++) {
      if (run.has(cell(row, 0))) tone(row, value);
    }
  }

  void set(int row, int column, String value, {Tone? tone}) =>
      run.change(cell(row, column), label: value, tone: tone);

  /// Moves a row to another line of the table.
  void place(int row, int slot) {
    for (final id in this.row(row)) {
      run.change(id, y: _y(slot));
    }
  }

  void drop(int row) => this.row(row).forEach(run.remove);
}
