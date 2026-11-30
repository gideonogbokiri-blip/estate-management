import 'package:flutter/material.dart';

import '../config/theme_preference.dart';
import '../theme/estate_theme.dart' as estate;
import 'terra_theme.dart';

/// Root shell that applies the saved light/dark preference to every app.
class ThemeAwareApp extends StatelessWidget {
  const ThemeAwareApp({
    super.key,
    required this.title,
    required this.home,
    this.useEstateTheme = false,
    this.debugShowCheckedModeBanner = false,
  });

  final String title;
  final Widget home;
  final bool useEstateTheme;
  final bool debugShowCheckedModeBanner;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: themeModeNotifier,
        builder: (context, mode, _) => MaterialApp(
          title: title,
          debugShowCheckedModeBanner: debugShowCheckedModeBanner,
          theme: useEstateTheme ? estate.EstateTheme.light() : TerraTheme.light(),
          darkTheme: TerraTheme.dark(),
          themeMode: mode,
          home: home,
        ),
      );
}

/// Reusable top-bar toggle button.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key, this.tooltip = 'Switch light / dark mode'});

  final String tooltip;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: themeModeNotifier,
        builder: (context, mode, _) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return IconButton(
            tooltip: tooltip,
            onPressed: () => toggleThemeMode(isDark ? ThemeMode.dark : ThemeMode.light),
            icon: Icon(isDark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined),
          );
        },
      );
}
