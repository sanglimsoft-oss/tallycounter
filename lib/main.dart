import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/controller.dart';
import 'data/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await FileStore.open();
  final data = await store.load();
  runApp(
    ProviderScope(
      overrides: [
        storeProvider.overrideWithValue(store),
        initialDataProvider.overrideWithValue(data),
      ],
      child: const App(),
    ),
  );
}
