// Walks through the main screens with made-up data. To save them for the README:
// SHOTS=1 flutter test test/readme
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tallycounter/app.dart';
import 'package:tallycounter/data/app_data.dart';
import 'package:tallycounter/data/controller.dart';
import 'package:tallycounter/data/platform.dart';
import 'package:tallycounter/data/store.dart';
import 'package:tallycounter_core/tallycounter_core.dart';

import 'shot.dart';

void main() {
  setUpAll(loadShotFonts);

  testWidgets('screenshots', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storeProvider.overrideWithValue(MemoryStore()),
          initialDataProvider.overrideWithValue(
            AppData(
              counters: [
                Counter(id: 'a', name: 'Pool laps', goal: 40, value: 26),
                Counter(id: 'b', name: 'Glasses of water', goal: 8, value: 5),
                Counter(id: 'c', name: 'Push-ups', step: 10, value: 120),
                Counter(id: 'd', name: 'Birds on the walk', value: 14),
              ],
            ),
          ),
          wakelockProvider.overrideWithValue((_) async {}),
          vibrateProvider.overrideWithValue(({bool strong = false}) async {}),
          soundProvider.overrideWithValue((_) async {}),
        ],
        child: const App(locale: Locale('en')),
      ),
    );
    await tester.pumpAndSettle();
    await saveShot(tester, 'home');

    await tester.tap(find.text('Pool laps'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('add')));
      await tester.pumpAndSettle();
    }
    await saveShot(tester, 'count');

    await tester.tap(find.byTooltip('History'));
    await tester.pumpAndSettle();
    await saveShot(tester, 'history');
  });
}
