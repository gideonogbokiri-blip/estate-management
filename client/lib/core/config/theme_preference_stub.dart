import 'package:flutter/material.dart';

final ValueNotifier<ThemeMode> themeModeNotifier =
    ValueNotifier<ThemeMode>(ThemeMode.light);

ThemeMode loadThemeMode() => themeModeNotifier.value;

void saveThemeMode(ThemeMode mode) => themeModeNotifier.value = mode;

void toggleThemeMode([ThemeMode? current]) {
  saveThemeMode((current ?? themeModeNotifier.value) == ThemeMode.dark
      ? ThemeMode.light
      : ThemeMode.dark);
}
