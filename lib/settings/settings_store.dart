import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../text/game_strings.dart';

class SettingsStore {
  SettingsStore();

  static const String languageKey = 'settings_language';
  static const String volumeKey = 'settings_master_volume';

  static const String swipeGuideUsedKey = 'earn_gold_swipe_guide_used';

  static const int minVolume = 0;
  static const int maxVolume = 100;

  static const int defaultVolume = maxVolume;

  static const GameLanguage defaultLanguage = GameLanguage.vietnamese;

  int get masterVolume => _masterVolume;
  int _masterVolume = defaultVolume;

  bool get isLoaded => _isLoaded;
  bool _isLoaded = false;

  bool get swipeGuideUsed => _swipeGuideUsed;
  bool _swipeGuideUsed = false;

  bool get isSwipeGuideDue => _isLoaded && !_swipeGuideUsed;

  Future<void> load() async {
    try {
      final store = await SharedPreferences.getInstance();
      final saved = store.getString(languageKey);
      if (saved != null) {
        currentLanguage = GameLanguage.fromCode(saved) ?? defaultLanguage;
      }
      final volume = store.getInt(volumeKey);
      if (volume != null) {
        _masterVolume = _withinRange(volume);
      }
      _swipeGuideUsed = store.getBool(swipeGuideUsedKey) ?? false;
    } catch (error) {
      debugPrint('SettingsStore: could not read the settings ($error)');
    }
    _isLoaded = true;
  }

  Future<void> setLanguage(GameLanguage language) async {
    currentLanguage = language;
    await _write((store) => store.setString(languageKey, language.code));
  }

  Future<void> setMasterVolume(int volume) async {
    _masterVolume = _withinRange(volume);
    await _write((store) => store.setInt(volumeKey, _masterVolume));
  }

  Future<void> markSwipeGuideUsed() async {
    if (_swipeGuideUsed) {
      return;
    }
    _swipeGuideUsed = true;
    await _write((store) => store.setBool(swipeGuideUsedKey, true));
  }

  Future<void> clearSwipeGuideUsed() async {
    _swipeGuideUsed = false;
    await _write((store) => store.remove(swipeGuideUsedKey));
  }

  int _withinRange(int volume) => volume.clamp(minVolume, maxVolume);

  Future<void> _write(Future<void> Function(SharedPreferences) save) async {
    try {
      await save(await SharedPreferences.getInstance());
    } catch (error) {
      debugPrint('SettingsStore: could not save a setting ($error)');
    }
  }
}
