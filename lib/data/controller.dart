import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tallycounter_core/tallycounter_core.dart';

import 'app_data.dart';
import 'store.dart';

final storeProvider = Provider<TallyStore>((ref) => MemoryStore());

final initialDataProvider = Provider<AppData>((ref) => const AppData());

/// Counts failed saves so the app can tell the user.
final saveErrorProvider = NotifierProvider<SaveErrors, int>(SaveErrors.new);

class SaveErrors extends Notifier<int> {
  @override
  int build() => 0;

  void report() => state++;
}

final tallyProvider = NotifierProvider<TallyController, AppData>(
  TallyController.new,
);

/// The counter with the given id, or null after it was deleted.
final counterProvider = Provider.family<Counter?, String>((ref, id) {
  for (final counter in ref.watch(tallyProvider).counters) {
    if (counter.id == id) return counter;
  }
  return null;
});

enum CountAction { add, subtract, reset, undo }

/// What a count did: nothing, a change, or a change that reached the goal.
enum CountResult { none, changed, goal }

class TallyController extends Notifier<AppData> {
  var _lastId = 0;

  @override
  AppData build() => ref.watch(initialDataProvider);

  TallyStore get _store => ref.read(storeProvider);

  void _watch(Future<void> write) => write.catchError((Object _) {
    if (ref.mounted) ref.read(saveErrorProvider.notifier).report();
  });

  void _save(AppData data) {
    state = data;
    _watch(_store.writeState(jsonEncode(data.stateToJson())));
  }

  String newId() {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    _lastId = stamp > _lastId ? stamp : _lastId + 1;
    return 'c$_lastId';
  }

  /// Adds [counter], or replaces the one with the same id.
  void put(Counter counter) {
    final exists = state.counters.any((c) => c.id == counter.id);
    _save(
      state.copyWith(
        counters: [
          for (final c in state.counters) c.id == counter.id ? counter : c,
          if (!exists) counter,
        ],
      ),
    );
  }

  CountResult apply(String id, CountAction action) {
    final before = state.counters.where((c) => c.id == id).firstOrNull;
    if (before == null) return CountResult.none;
    final now = DateTime.now();
    return _commit(before, switch (action) {
      CountAction.add => before.increment(now),
      CountAction.subtract => before.decrement(now),
      CountAction.reset => before.reset(now),
      CountAction.undo => before.undo(now),
    });
  }

  /// Jumps to a typed [value]; undo takes it back.
  CountResult setValue(String id, int value) {
    final before = state.counters.where((c) => c.id == id).firstOrNull;
    if (before == null) return CountResult.none;
    return _commit(before, before.setValue(value, DateTime.now()));
  }

  CountResult _commit(Counter before, Change? change) {
    if (change == null) return CountResult.none;
    var log = [...state.log, change.entry];
    if (log.length > maxLogEntries) {
      log = log.sublist(log.length - maxLogEntries);
    }
    _save(
      state.copyWith(
        counters: [
          for (final c in state.counters)
            c.id == before.id ? change.counter : c,
        ],
        log: log,
      ),
    );
    _watch(_store.appendLog(encodeLogLine(change.entry)));
    return before.reachesGoal(change.counter)
        ? CountResult.goal
        : CountResult.changed;
  }

  /// [newIndex] is the position after the counter was taken out.
  void reorder(int oldIndex, int newIndex) {
    final counters = [...state.counters];
    counters.insert(newIndex, counters.removeAt(oldIndex));
    _save(state.copyWith(counters: counters));
  }

  /// Removes a counter and returns how to put it back. Its history stays
  /// until the app next starts.
  void Function() delete(String id) {
    final index = state.counters.indexWhere((c) => c.id == id);
    final removed = state.counters[index];
    _save(state.copyWith(counters: [...state.counters]..removeAt(index)));
    return () {
      if (state.counters.any((c) => c.id == id)) return;
      final counters = [...state.counters];
      counters.insert(index.clamp(0, counters.length), removed);
      _save(state.copyWith(counters: counters));
    };
  }

  void clearHistory(String id) {
    final log = [
      for (final e in state.log)
        if (e.counterId != id) e,
    ];
    state = state.copyWith(log: log);
    _watch(_store.writeLog(encodeLog(log)));
  }

  void setSettings(Settings settings) =>
      _save(state.copyWith(settings: settings));
}
