import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App theme mode. Default = light. Changed by the sun/moon button
/// and remembered between launches.
final ValueNotifier<ThemeMode> themeModeNotifier =
    ValueNotifier<ThemeMode>(ThemeMode.light);

const String _prefKey = 'theme_mode';

/// Call once before runApp: restores the saved theme, then starts saving changes.
Future<void> loadThemeMode() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKey);
    if (saved == 'dark') {
      themeModeNotifier.value = ThemeMode.dark;
    } else if (saved == 'light') {
      themeModeNotifier.value = ThemeMode.light;
    }
  } catch (_) {
    // if storage fails, the app simply starts in light mode
  }
  themeModeNotifier.addListener(_save);
}

Future<void> _save() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefKey,
      themeModeNotifier.value == ThemeMode.dark ? 'dark' : 'light',
    );
  } catch (_) {}
}