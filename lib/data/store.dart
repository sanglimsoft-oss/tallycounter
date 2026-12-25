import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:tallycounter_core/tallycounter_core.dart';

import 'app_data.dart';

/// Where the app data is written.
abstract class TallyStore {
  Future<void> writeState(String contents);

  Future<void> appendLog(String line);

  Future<void> writeLog(String contents);
}

/// Keeps the data in memory, for tests.
class MemoryStore implements TallyStore {
  String? state;
  String log = '';

  @override
  Future<void> writeState(String contents) async => state = contents;

  @override
  Future<void> appendLog(String line) async => log += line;

  @override
  Future<void> writeLog(String contents) async => log = contents;
}

/// Counters and settings are one JSON file that is replaced in one step. The
/// log is a second file that grows by one line per change, so a tap does not
/// rewrite the whole history. Writes run one after another.
class FileStore implements TallyStore {
  FileStore(this.directory);

  final Directory directory;
  Future<void> _last = Future.value();
  String? _pendingState;
  Future<void>? _stateWrite;

  File get stateFile => File('${directory.path}/counters.json');
  File get logFile => File('${directory.path}/history.jsonl');

  static Future<FileStore> open() async =>
      FileStore(await getApplicationSupportDirectory());

  /// Reads the saved data. A file that cannot be fully read is copied aside
  /// before anything overwrites it.
  Future<AppData> load() async {
    var counters = <Counter>[];
    var settings = const Settings();
    var broken = false;
    if (await stateFile.exists()) {
      try {
        final json = jsonDecode(await stateFile.readAsString());
        if (json case {'counters': final List<dynamic> list}) {
          settings = Settings.fromJson(json['settings']);
          for (final item in list) {
            try {
              counters.add(Counter.fromJson(item));
            } on FormatException {
              broken = true;
            }
          }
        } else {
          broken = true;
        }
      } on FormatException {
        broken = true;
      } on FileSystemException {
        // Also thrown for bytes that are not UTF-8.
        broken = true;
      }
      if (broken) await _setAside(stateFile);
    }

    var log = <LogEntry>[];
    if (await logFile.exists()) {
      try {
        final text = utf8.decode(
          await logFile.readAsBytes(),
          allowMalformed: true,
        );
        log = decodeLog(text);
        // Entries of deleted counters go, unless a counter could not be read.
        final ids = {for (final c in counters) c.id};
        var kept = broken
            ? log
            : [
                for (final e in log)
                  if (ids.contains(e.counterId)) e,
              ];
        if (kept.length > maxLogEntries) {
          kept = kept.sublist(kept.length - maxLogEntries);
        }
        // A cut-off last line would swallow the next one appended.
        final cutOff = text.isNotEmpty && !text.endsWith('\n');
        if (kept.length != log.length || cutOff) {
          log = kept;
          await writeLog(encodeLog(kept));
        }
      } on FileSystemException {
        await _setAside(logFile);
      }
    }
    return AppData(counters: counters, settings: settings, log: log);
  }

  Future<void> _setAside(File file) async {
    try {
      await file.copy('${file.path}.broken');
    } on FileSystemException {
      // The app must still start when the copy cannot be made.
    }
  }

  Future<void> _queue(Future<void> Function() write) {
    final next = _last.catchError((Object _) {}).then((_) => write());
    _last = next;
    return next;
  }

  Future<void> _replace(File file, String contents) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(contents, flush: true);
    await temp.rename(file.path);
  }

  @override
  Future<void> writeState(String contents) {
    // Fast taps share one write of the newest state instead of queueing one
    // file replacement each.
    _pendingState = contents;
    return _stateWrite ??= _queue(() {
      final latest = _pendingState!;
      _stateWrite = null;
      return _replace(stateFile, latest);
    });
  }

  @override
  Future<void> appendLog(String line) => _queue(
    () => logFile.writeAsString(line, mode: FileMode.append, flush: true),
  );

  @override
  Future<void> writeLog(String contents) =>
      _queue(() => _replace(logFile, contents));
}
