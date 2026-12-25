import 'dart:convert';

import 'counter.dart';

/// The log keeps at most this many entries; the oldest are dropped.
const maxLogEntries = 50000;

/// One entry as a line of the log file.
String encodeLogLine(LogEntry entry) => '${jsonEncode(entry.toJson())}\n';

String encodeLog(Iterable<LogEntry> entries) =>
    entries.map(encodeLogLine).join();

/// Reads a log file. A line cut off by a crash is skipped.
List<LogEntry> decodeLog(String text) {
  final entries = <LogEntry>[];
  for (final line in const LineSplitter().convert(text)) {
    try {
      final entry = LogEntry.fromJson(jsonDecode(line));
      if (entry != null) entries.add(entry);
    } on FormatException {
      continue;
    }
  }
  return entries;
}

/// The net amount counted on each day (local time), newest day first. Resets
/// are not counting, so they are left out.
List<({DateTime day, int total})> dailyTotals(Iterable<LogEntry> entries) {
  final totals = <DateTime, int>{};
  for (final e in entries) {
    if (e.kind != EntryKind.count && e.kind != EntryKind.undo) continue;
    final day = DateTime(e.time.year, e.time.month, e.time.day);
    totals[day] = (totals[day] ?? 0) + e.delta;
  }
  final days = totals.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final d in days) (day: d, total: totals[d]!)];
}

String _two(int n) => n.toString().padLeft(2, '0');

String formatDay(DateTime t) => '${t.year}-${_two(t.month)}-${_two(t.day)}';

String formatTime(DateTime t) =>
    '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';

String _cell(String text) {
  // Spreadsheets run a cell that starts like a formula.
  final safe = text.startsWith(RegExp(r'[=+\-@\t\r]')) ? "'$text" : text;
  return safe.contains(RegExp('[",\r\n]'))
      ? '"${safe.replaceAll('"', '""')}"'
      : safe;
}

/// The log as CSV, oldest first. [names] maps counter ids to names.
String toCsv(Iterable<LogEntry> entries, Map<String, String> names) {
  final out = StringBuffer('date,time,counter,type,change,value\r\n');
  for (final e in entries) {
    out.write(
      '${formatDay(e.time)},${formatTime(e.time)},'
      '${_cell(names[e.counterId] ?? '')},${e.kind.name},'
      '${e.delta},${e.value}\r\n',
    );
  }
  return out.toString();
}
