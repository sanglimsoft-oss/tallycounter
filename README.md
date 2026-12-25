# Tally Counter

A tally counter for Android and iOS, in English and Korean. No ads, no
accounts, no network access by the app; everything stays on the device.

| Counters | Counting | History |
|---|---|---|
| <img src="docs/home.png" width="240" alt="Counters shown as tiles"> | <img src="docs/count.png" width="240" alt="Large count with a goal"> | <img src="docs/history.png" width="240" alt="List of changes by time"> |

## Features

- Any number of counters with a name, a color and a custom order. A deleted
  counter can be brought back right away.
- Per counter: step, goal, start value and whether it may go below zero.
- Reaching a goal is shown on screen, with a vibration and a chime.
- A large tap area to add, plus subtract, reset (with confirmation) and undo.
- Keyboard and remote keys on the counting screen:
  add with Space, Enter, `+`, `=`, Up, Right, Page Down or Play/Next;
  subtract with `-`, Down, Left, Page Up or Previous;
  undo with Backspace or Ctrl/Cmd+Z.
- Volume buttons count on Android.
- History with a time-stamped log, daily totals and CSV export.
- Settings for vibration, tap sound and keeping the screen on.

## Structure

- `packages/tallycounter_core`: pure Dart counting rules, history, CSV and
  the synthesized sounds.
- `lib/data`: state, storage and platform services.
- `lib/features`: the screens.
- `android/.../MainActivity.kt`: volume button handling.

## Build

Requires Flutter (stable) with Dart 3.13 or newer. iOS 15.0 or newer.

```sh
flutter pub get
flutter run
flutter test
(cd packages/tallycounter_core && dart test)
```

## Known limits

- iOS does not let apps take over the volume buttons, so they do not count
  there. Remotes that act as a volume button therefore work on Android only.
- Which keys a Bluetooth remote sends depends on the remote.
- Vibration and sound follow the device settings, such as silent mode or
  disabled touch feedback.
- The history keeps the latest 50,000 entries; daily totals are computed from
  them. The history of a deleted counter is removed at the next start.
- Undo goes back up to 100 changes per counter.
- Volume buttons, remotes, vibration and sound have not been checked on real
  devices.

## License

Apache License 2.0. See `LICENSE` and `NOTICE`.
