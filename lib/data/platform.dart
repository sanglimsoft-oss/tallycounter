import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tallycounter_core/tallycounter_core.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Only Android lets an app take over the volume buttons.
bool get hasVolumeKeys => defaultTargetPlatform == TargetPlatform.android;

/// Turns the screen wake lock on or off. Overridden in tests.
final wakelockProvider = Provider<Future<void> Function(bool)>(
  (ref) => (on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } on Exception {
      // Keeping the screen on is a convenience; counting works without it.
    }
  },
);

/// Vibrates, longer when [strong]. Overridden in tests.
final vibrateProvider = Provider<Future<void> Function({bool strong})>(
  (ref) =>
      ({strong = false}) =>
          strong ? HapticFeedback.vibrate() : HapticFeedback.mediumImpact(),
);

/// Plays one of the synthesized sounds. Overridden in tests.
final soundProvider = Provider<Future<void> Function(Tone)>((ref) {
  final sounds = _Sounds();
  ref.onDispose(sounds.dispose);
  return sounds.play;
});

class _Sounds {
  final _players = <Tone, Future<AudioPlayer>>{};

  Future<AudioPlayer> _load(Tone tone) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/tone_${tone.name}.wav');
    await file.writeAsBytes(toneWav(tone), flush: true);
    final player = AudioPlayer();
    // Do not stop the user's music, and stay quiet in silent mode.
    await player.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.assistanceSonification,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
      ),
    );
    await player.setReleaseMode(ReleaseMode.stop);
    await player.setSource(DeviceFileSource(file.path));
    return player;
  }

  Future<void> play(Tone tone) async {
    try {
      final player = await _players.putIfAbsent(tone, () => _load(tone));
      await player.stop();
      await player.resume();
    } on Exception {
      // A missing sound must not stop the count; try to load it again later.
      _players.remove(tone)?.ignore();
    }
  }

  void dispose() {
    for (final player in _players.values) {
      player.then((p) => p.dispose()).ignore();
    }
  }
}

/// The Android volume buttons, taken over while there is a listener.
class VolumeKeys {
  static const _channel = MethodChannel('app.tallycounter/keys');

  /// Sends presses to [onPress]; null gives the buttons back to the system.
  Future<void> listen(void Function(bool up)? onPress) async {
    if (!hasVolumeKeys) return;
    _channel.setMethodCallHandler(
      onPress == null
          ? null
          : (call) async {
              if (call.method == 'volume') onPress(call.arguments == true);
            },
    );
    try {
      await _channel.invokeMethod<void>('setCapture', onPress != null);
    } on PlatformException {
      // The buttons then keep changing the volume.
    } on MissingPluginException {
      // Same.
    }
  }
}

final volumeKeysProvider = Provider<VolumeKeys>((ref) => VolumeKeys());

/// Opens the system share sheet with a CSV file. Overridden in tests.
final shareCsvProvider =
    Provider<Future<void> Function(String csv, Rect? origin)>(
      (ref) => (csv, origin) async {
        // The byte order mark makes spreadsheets read Korean correctly.
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(utf8.encode('\u{FEFF}$csv'), mimeType: 'text/csv'),
            ],
            fileNameOverrides: const ['tally.csv'],
            sharePositionOrigin: origin,
          ),
        );
      },
    );
