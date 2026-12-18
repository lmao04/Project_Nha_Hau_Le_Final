import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'audio/audio_manager.dart';
import 'screens/main_menu_screen.dart';
import 'settings/settings_store.dart';
import 'text/language_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  await AudioManager.instance.init();

  final settings = SettingsStore();
  await settings.load();
  await AudioManager.instance.setMasterVolume(settings.masterVolume);

  runApp(NhaHauLeApp(settings: settings));
}

class NhaHauLeApp extends StatelessWidget {
  const NhaHauLeApp({required this.settings, super.key});

  final SettingsStore settings;

  @override
  Widget build(BuildContext context) {
    return LanguageScope(
      builder: (context) => MaterialApp(
        title: 'Nha Hau Le',
        debugShowCheckedModeBanner: false,
        theme: _buildTheme(),
        home: MainMenuScreen(settings: settings),
      ),
    );
  }

  static ThemeData _buildTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF0E141B),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2C3E50),
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }
}
