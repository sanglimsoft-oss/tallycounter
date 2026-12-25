/// Values are kept within this distance of zero.
const maxValue = 999999999;

/// How many taps can be taken back per counter.
const maxUndo = 100;

int _bounded(int v) => v.clamp(-maxValue, maxValue);

/// What undo needs to put a counter back.
class UndoStep {
  const UndoStep(this.value, {this.wasReset = false, this.wasSet = false});

  /// The value before the change.
  final int value;
  final bool wasReset;

  /// The change was a value typed in.
  final bool wasSet;
}

enum EntryKind {
  /// Adding or subtracting.
  count,

  /// Back to the start value.
  reset,

  /// A [count] taken back.
  undo,

  /// A [reset] taken back.
  restore,

  /// A value typed in, or that taken back; not counting.
  set,
}

/// One change of one counter.
class LogEntry {
  const LogEntry({
    required this.time,
    required this.counterId,
    required this.kind,
    required this.delta,
    required this.value,
  });

  final DateTime time;
  final String counterId;
  final EntryKind kind;
  final int delta;

  /// The value after the change.
  final int value;

  Map<String, Object> toJson() => {
        't': time.millisecondsSinceEpoch,
        'c': counterId,
        'k': kind.name,
        'd': delta,
        'v': value,
      };

  /// Null when [json] is not an entry.
  static LogEntry? fromJson(Object? json) {
    if (json
        case {
          't': final int t,
          'c': final String c,
          'k': final String k,
          'd': final int d,
          'v': final int v,
        }) {
      final kind = EntryKind.values.asNameMap()[k];
      // The range DateTime accepts.
      if (kind == null || t.abs() > 8640000000000000) return null;
      return LogEntry(
        time: DateTime.fromMillisecondsSinceEpoch(t),
        counterId: c,
        kind: kind,
        delta: d,
        value: v,
      );
    }
    return null;
  }
}

/// The counter after a change, with the entry to log.
typedef Change = ({Counter counter, LogEntry entry});

class Counter {
  Counter({
    required this.id,
    required this.name,
    this.color = 0,
    int step = 1,
    int start = 0,
    this.goal,
    this.allowNegative = false,
    int? value,
    this.undoSteps = const [],
  })  : step = step.clamp(1, maxValue),
        start = _floor(start, allowNegative),
        value = _floor(value ?? start, allowNegative);

  static int _floor(int v, bool allowNegative) =>
      allowNegative || v > 0 ? _bounded(v) : 0;

  final String id;
  final String name;

  /// Index into the color list of the app.
  final int color;
  final int step;
  final int start;
  final int? goal;
  final bool allowNegative;
  final int value;
  final List<UndoStep> undoSteps;

  /// A goal below the start value is reached by counting down.
  bool _meets(int v) {
    final target = goal;
    if (target == null) return false;
    return target >= start ? v >= target : v <= target;
  }

  bool get goalReached => _meets(value);

  /// Whether going from this counter to [after] crossed the goal.
  bool reachesGoal(Counter after) => !goalReached && after.goalReached;

  /// How much of the way from the start to the goal is done, 0 to 1.
  double? get progress {
    final target = goal;
    if (target == null) return null;
    if (goalReached) return 1;
    final span = target - start;
    if (span == 0) return 0;
    return ((value - start) / span).clamp(0.0, 1.0);
  }

  Counter _with({required int value, required List<UndoStep> undoSteps}) =>
      Counter(
        id: id,
        name: name,
        color: color,
        step: step,
        start: start,
        goal: goal,
        allowNegative: allowNegative,
        value: value,
        undoSteps: undoSteps,
      );

  /// New settings; the current value stays unless the new rules forbid it.
  Counter edit({
    required String name,
    required int color,
    required int step,
    required int start,
    required int? goal,
    required bool allowNegative,
  }) =>
      Counter(
        id: id,
        name: name,
        color: color,
        step: step,
        start: start,
        goal: goal,
        allowNegative: allowNegative,
        value: value,
        undoSteps: undoSteps,
      );

  Change? _move(int next, EntryKind kind, DateTime now) {
    if (next == value) return null;
    final steps = [
      ...undoSteps,
      UndoStep(
        value,
        wasReset: kind == EntryKind.reset,
        wasSet: kind == EntryKind.set,
      ),
    ];
    if (steps.length > maxUndo) steps.removeAt(0);
    return (
      counter: _with(value: next, undoSteps: steps),
      entry: LogEntry(
        time: now,
        counterId: id,
        kind: kind,
        delta: next - value,
        value: next,
      ),
    );
  }

  /// One step up, or null at the upper limit.
  Change? increment(DateTime now) =>
      _move(_bounded(value + step), EntryKind.count, now);

  /// One step down, or null when the value cannot go lower.
  Change? decrement(DateTime now) =>
      _move(_floor(value - step, allowNegative), EntryKind.count, now);

  Change? reset(DateTime now) => _move(start, EntryKind.reset, now);

  /// Jumps to [next], kept within the limits, or null when nothing changes.
  Change? setValue(int next, DateTime now) =>
      _move(_floor(next, allowNegative), EntryKind.set, now);

  /// Takes back the last change, or null when there is none.
  Change? undo(DateTime now) {
    if (undoSteps.isEmpty) return null;
    final last = undoSteps.last;
    final back = _floor(last.value, allowNegative);
    return (
      counter: _with(
        value: back,
        undoSteps: undoSteps.sublist(0, undoSteps.length - 1),
      ),
      entry: LogEntry(
        time: now,
        counterId: id,
        kind: last.wasSet
            ? EntryKind.set
            : last.wasReset
                ? EntryKind.restore
                : EntryKind.undo,
        delta: back - value,
        value: back,
      ),
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'color': color,
        'step': step,
        'start': start,
        'goal': goal,
        'allowNegative': allowNegative,
        'value': value,
        'undo': [
          for (final s in undoSteps)
            [s.value, s.wasSet ? 2 : (s.wasReset ? 1 : 0)],
        ],
      };

  /// Throws [FormatException] when [json] is not a counter.
  factory Counter.fromJson(Object? json) {
    if (json
        case {
          'id': final String id,
          'name': final String name,
          'value': final int value,
        }) {
      final undo = json['undo'];
      int? number(String key) => json[key] is int ? json[key] as int : null;
      return Counter(
        id: id,
        name: name,
        color: number('color') ?? 0,
        step: number('step') ?? 1,
        start: number('start') ?? 0,
        goal: number('goal'),
        allowNegative: json['allowNegative'] == true,
        value: value,
        undoSteps: [
          if (undo is List)
            for (final s in undo)
              if (s case [final int v, final int r])
                UndoStep(v, wasReset: r == 1, wasSet: r == 2),
        ],
      );
    }
    throw const FormatException('not a counter');
  }
}
