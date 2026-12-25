import 'package:flutter/painting.dart';

/// The marker colors a user can give a counter. They are user data, so they
/// stay the same whatever the app theme is.
const counterColors = [
  Color(0xFF4C78A8),
  Color(0xFF3F8C8C),
  Color(0xFF5B8C5A),
  Color(0xFF8A8444),
  Color(0xFFB0793A),
  Color(0xFFA8554C),
  Color(0xFF9C5B7D),
  Color(0xFF6B6FA8),
];

Color counterColor(int index) => counterColors[index % counterColors.length];
