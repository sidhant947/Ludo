import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const String _keyThemeMode = 'ludo_theme_mode';
  static const String _keyHapticFeedback = 'ludo_haptic_feedback';
  static const String _keySoundEnabled = 'ludo_sound_enabled';
  static const String _keySavedGame = 'ludo_saved_game';
  static const String _keyGamesPlayed = 'ludo_games_played';
  static const String _keyGamesWon = 'ludo_games_won';

  static Future<ThemeMode> getThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final modeStr = prefs.getString(_keyThemeMode);
    return switch (modeStr) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  static Future<void> setThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final modeStr = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await prefs.setString(_keyThemeMode, modeStr);
  }

  static Future<bool> getHapticFeedback() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyHapticFeedback) ?? true;
  }

  static Future<void> setHapticFeedback(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHapticFeedback, enabled);
  }

  static Future<bool> getSoundEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keySoundEnabled) ?? true;
  }

  static Future<void> setSoundEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySoundEnabled, enabled);
  }

  static Future<void> saveGameState(Map<String, dynamic> state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keySavedGame, jsonEncode(state));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> loadGameState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keySavedGame);
      if (raw == null || raw.isEmpty) return null;
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearGameState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keySavedGame);
    } catch (_) {}
  }

  static Future<({int played, int won})> getStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (
        played: prefs.getInt(_keyGamesPlayed) ?? 0,
        won: prefs.getInt(_keyGamesWon) ?? 0,
      );
    } catch (_) {
      return (played: 0, won: 0);
    }
  }

  static Future<void> recordGameResult({required bool won}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final played = (prefs.getInt(_keyGamesPlayed) ?? 0) + 1;
      await prefs.setInt(_keyGamesPlayed, played);
      if (won) {
        final wins = (prefs.getInt(_keyGamesWon) ?? 0) + 1;
        await prefs.setInt(_keyGamesWon, wins);
      }
    } catch (_) {}
  }
}
