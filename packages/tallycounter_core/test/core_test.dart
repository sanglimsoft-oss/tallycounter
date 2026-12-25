import 'dart:typed_data';

import 'package:tallycounter_core/tallycounter_core.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime(2026, 3, 1, 9, 5, 7);

  test('step, floor at zero and undo', () {
    var c = Counter(id: 'a', name: 'A', step: 5);
    expect(c.decrement(now), isNull);
    c = c.increment(now)!.counter;
    expect(c.value, 5);
    c = c.edit(
      name: 'A',
      color: 0,
      step: 3,
      start: 0,
      goal: null,
      allowNegative: false,
    );
    c = c.decrement(now)!.counter;
    expect(c.value, 2);
    final last = c.decrement(now)!;
    expect(last.entry.delta, -2);
    expect(last.counter.value, 0);
    expect(last.counter.undo(now)!.counter.value, 2);
  });

  test('reset goes to the start value and can be taken back', () {
    var c = Counter(id: 'a', name: 'A', start: 10);
    c = c.increment(now)!.counter;
    c = c.reset(now)!.counter;
    expect(c.value, 10);
    final back = c.undo(now)!;
    expect(back.counter.value, 11);
    expect(back.entry.kind, EntryKind.restore);
  });

  test('a goal is reached once, counting up or down', () {
    var up = Counter(id: 'a', name: 'A', goal: 2);
    up = up.increment(now)!.counter;
    final second = up.increment(now)!.counter;
    expect(up.reachesGoal(second), isTrue);
    expect(second.reachesGoal(second.increment(now)!.counter), isFalse);
    final down = Counter(id: 'b', name: 'B', start: 3, goal: 2);
    expect(down.goalReached, isFalse);
    expect(down.reachesGoal(down.decrement(now)!.counter), isTrue);
  });

  test('negative values only when allowed', () {
    expect(Counter(id: 'a', name: 'A', start: -4).value, 0);
    final c = Counter(id: 'a', name: 'A', allowNegative: true);
    expect(c.decrement(now)!.counter.value, -1);
  });

  test('a counter survives JSON', () {
    final c = Counter(
      id: 'a',
      name: '물',
      goal: 8,
    ).increment(now)!.counter;
    final read = Counter.fromJson(c.toJson());
    expect((read.name, read.value, read.goal), ('물', 1, 8));
    expect(read.undo(now)!.counter.value, 0);
    expect(() => Counter.fromJson({'id': 1}), throwsFormatException);
  });

  test('log, daily totals and CSV', () {
    var c = Counter(id: 'a', name: 'A');
    final entries = <LogEntry>[];
    for (final change in [
      (Counter x) => x.increment(now),
      (Counter x) => x.increment(now),
      (Counter x) => x.undo(now),
      (Counter x) => x.reset(now),
      (Counter x) => x.increment(DateTime(2026, 3, 2)),
    ]) {
      final r = change(c)!;
      c = r.counter;
      entries.add(r.entry);
    }
    final read = decodeLog('${encodeLog(entries)}{"t": 1');
    expect(read, hasLength(5));
    expect([for (final d in dailyTotals(read)) d.total], [1, 1]);
    final csv = toCsv(read, {'a': '=1,"x"'});
    expect(csv, contains('2026-03-01,09:05:07,"\'=1,""x""",count,1,1'));
  });

  test('tones are WAV files', () {
    for (final tone in Tone.values) {
      final wav = toneWav(tone);
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(
        ByteData.sublistView(wav).getUint32(40, Endian.little),
        wav.length - 44,
      );
    }
  });
}
