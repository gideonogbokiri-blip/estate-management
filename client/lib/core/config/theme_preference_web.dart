import 'dart:html' as html;

import 'package:flutter/material.dart';

const _key = 'lancon_theme_mode';

/// Shared notifier so a toggle anywhere rebuilds the app root.
final ValueNotifier<ThemeMode> themeModeNotifier =
    ValueNotifier<ThemeMode>(_load());

ThemeMode _load() {
  final value = html.window.localStorage[_key];
  if (value == 'dark') return ThemeMode.dark;
  if (value == 'light') return ThemeMode.light;
  return ThemeMode.system;
}

ThemeMode loadThemeMode() => themeModeNotifier.value;

void saveThemeMode(ThemeMode mode) {
  html.window.localStorage[_key] = switch (mode) {
    ThemeMode.dark => 'dark',
    ThemeMode.light => 'light',
    ThemeMode.system => 'system',
  };
  themeModeNotifier.value = mode;
}

void toggleThemeMode([ThemeMode? current]) {
  final mode = current ?? themeModeNotifier.value;
  saveThemeMode(mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
}
