import 'package:tallycounter_core/tallycounter_core.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime(2026, 1, 1, 12);

  test('a typed value is undoable and not counted', () {
    final set = Counter(id: 'a', name: 'n').setValue(40, now)!;
    expect(set.counter.value, 40);
    expect(set.entry.kind, EntryKind.set);

    final saved = Counter.fromJson(set.counter.toJson());
    final back = saved.undo(now)!;
    expect(back.counter.value, 0);
    expect(back.entry.kind, EntryKind.set);
    expect(dailyTotals([set.entry, back.entry]), isEmpty);
  });

  test('the value stays within the limits', () {
    final counter = Counter(id: 'a', name: 'n', value: 3);
    expect(counter.setValue(-5, now)!.counter.value, 0);
    expect(counter.setValue(3, now), isNull);
  });
}
