import 'package:tallycounter_core/tallycounter_core.dart';

/// The tap sounds a user can pick.
const tapTones = [Tone.click, Tone.beep, Tone.wood, Tone.bell];

class Settings {
  const Settings({
    this.vibrate = true,
    this.sound = Tone.click,
    this.keepAwake = true,
    this.volumeKeys = true,
  });

  final bool vibrate;

  /// The tap sound; null is silent.
  final Tone? sound;
  final bool keepAwake;
  final bool volumeKeys;

  Settings copyWith({
    bool? vibrate,
    Tone? Function()? sound,
    bool? keepAwake,
    bool? volumeKeys,
  }) => Settings(
    vibrate: vibrate ?? this.vibrate,
    sound: sound == null ? this.sound : sound(),
    keepAwake: keepAwake ?? this.keepAwake,
    volumeKeys: volumeKeys ?? this.volumeKeys,
  );

  Map<String, Object> toJson() => {
    'vibrate': vibrate,
    'sound': sound?.name ?? 'off',
    'keepAwake': keepAwake,
    'volumeKeys': volumeKeys,
  };

  factory Settings.fromJson(Object? json) {
    if (json is! Map) return const Settings();
    final sound = json['sound'];
    return Settings(
      vibrate: json['vibrate'] != false,
      sound: sound == 'off'
          ? null
          : Tone.values.asNameMap()[sound] ?? Tone.click,
      keepAwake: json['keepAwake'] != false,
      volumeKeys: json['volumeKeys'] != false,
    );
  }
}

class AppData {
  const AppData({
    this.counters = const [],
    this.settings = const Settings(),
    this.log = const [],
  });

  /// In the order shown.
  final List<Counter> counters;
  final Settings settings;

  /// Oldest first.
  final List<LogEntry> log;

  AppData copyWith({
    List<Counter>? counters,
    Settings? settings,
    List<LogEntry>? log,
  }) => AppData(
    counters: counters ?? this.counters,
    settings: settings ?? this.settings,
    log: log ?? this.log,
  );

  /// Everything but the log, which has its own file.
  Map<String, Object> stateToJson() => {
    'counters': [for (final c in counters) c.toJson()],
    'settings': settings.toJson(),
  };
}
