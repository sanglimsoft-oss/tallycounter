import 'dart:math';
import 'dart:typed_data';

/// The sounds, all synthesized here so no audio files are shipped.
enum Tone { click, beep, wood, bell, goal }

const _rate = 22050;

/// A note that starts [at] seconds in and fades out.
typedef _Note = ({double at, double length, double hz, double decay});

const Map<Tone, List<_Note>> _notes = {
  Tone.click: [(at: 0, length: 0.03, hz: 1800, decay: 140)],
  Tone.beep: [(at: 0, length: 0.09, hz: 880, decay: 18)],
  Tone.wood: [(at: 0, length: 0.08, hz: 420, decay: 55)],
  Tone.bell: [(at: 0, length: 0.35, hz: 1320, decay: 11)],
  Tone.goal: [
    (at: 0, length: 0.18, hz: 784, decay: 9),
    (at: 0.14, length: 0.18, hz: 988, decay: 9),
    (at: 0.28, length: 0.45, hz: 1175, decay: 6),
  ],
};

/// [tone] as a 16-bit mono WAV file.
Uint8List toneWav(Tone tone) {
  final notes = _notes[tone]!;
  final seconds = notes.map((n) => n.at + n.length).reduce(max);
  final samples = Float64List((seconds * _rate).round());
  for (final n in notes) {
    final first = (n.at * _rate).round();
    final count = (n.length * _rate).round();
    for (var i = 0; i < count && first + i < samples.length; i++) {
      final t = i / _rate;
      // Short ramps at both ends avoid pops.
      final edge = min(1.0, min(i, count - i) / 40);
      samples[first + i] +=
          sin(2 * pi * n.hz * t) * exp(-n.decay * t) * edge * 0.6;
    }
  }
  final bytes = ByteData(44 + samples.length * 2);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      bytes.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  bytes.setUint32(4, 36 + samples.length * 2, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little); // PCM
  bytes.setUint16(22, 1, Endian.little); // mono
  bytes.setUint32(24, _rate, Endian.little);
  bytes.setUint32(28, _rate * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  bytes.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    bytes.setInt16(44 + i * 2, v, Endian.little);
  }
  return bytes.buffer.asUint8List();
}
