import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tallycounter/app.dart';
import 'package:tallycounter/data/app_data.dart';
import 'package:tallycounter/data/controller.dart';
import 'package:tallycounter/data/platform.dart';
import 'package:tallycounter/data/store.dart';
import 'package:tallycounter_core/tallycounter_core.dart';

Future<MemoryStore> pumpApp(
  WidgetTester tester, {
  AppData data = const AppData(),
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = MemoryStore();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        storeProvider.overrideWithValue(store),
        initialDataProvider.overrideWithValue(data),
        wakelockProvider.overrideWithValue((_) async {}),
        vibrateProvider.overrideWithValue(({bool strong = false}) async {}),
        soundProvider.overrideWithValue((_) async {}),
      ],
      child: App(locale: locale),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

String value(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('value'))).data!;

void main() {
  final long = AppData(
    counters: [
      Counter(
        id: 'a',
        name: 'A very long counter name that does not fit on one line at all',
        step: 999999999,
        goal: 999999999,
        value: 999999998,
      ),
    ],
  );

  testWidgets('create a counter, count, undo and reset', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.text('New counter'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Laps');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laps'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add')));
    await tester.tap(find.byKey(const Key('add')));
    await tester.pump();
    expect(value(tester), '2');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(value(tester), '2');
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(value(tester), '3');

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Reset').last);
    await tester.pumpAndSettle();
    expect(value(tester), '0');
    expect(decodeLog(store.log), hasLength(6));
    expect(jsonDecode(store.state!)['counters'][0]['value'], 0);

    await tester.tap(find.byTooltip('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('By day'));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('a deleted counter can be brought back', (tester) async {
    await pumpApp(
      tester,
      data: AppData(
        counters: [Counter(id: 'a', name: 'Cups')],
      ),
    );
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Cups'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Cups'), findsOneWidget);
  });

  for (final language in ['en', 'ko']) {
    testWidgets('screens fit a small phone ($language)', (tester) async {
      final korean = language == 'ko';
      await pumpApp(tester, data: long, locale: Locale(language));
      await tester.tap(find.textContaining('A very long'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(korean ? '수정' : 'Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(korean ? '기록' : 'History'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(korean ? '설정' : 'Settings'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  test('counters and history come back after a restart', () async {
    final dir = await Directory.systemTemp.createTemp('tally');
    addTearDown(() => dir.delete(recursive: true));
    final store = FileStore(dir);
    final change = Counter(id: 'a', name: 'A').increment(DateTime(2026))!;
    await store.writeState(
      jsonEncode(AppData(counters: [change.counter]).stateToJson()),
    );
    await store.appendLog(encodeLogLine(change.entry));
    await store.appendLog('{"t": 1');
    final data = await FileStore(dir).load();
    expect(data.counters.single.value, 1);
    expect(data.log, hasLength(1));
    expect(await store.logFile.readAsString(), encodeLog(data.log));
  });

  test('unreadable counters are set aside and the app still loads', () async {
    final dir = await Directory.systemTemp.createTemp('tally');
    addTearDown(() => dir.delete(recursive: true));
    final store = FileStore(dir);
    await store.stateFile.writeAsBytes([0xff, 0xfe, 0x7b]);
    expect((await store.load()).counters, isEmpty);
    expect(await File('${store.stateFile.path}.broken').exists(), isTrue);
  });
}
