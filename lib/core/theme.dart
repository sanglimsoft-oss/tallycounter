import 'package:flutter/material.dart';

/// The color this app is recognized by. Everything else is shared by all apps.
const appSeed = Color(0xFF3B5B7A);

ThemeData appTheme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: appSeed,
    brightness: brightness,
  ),
);
