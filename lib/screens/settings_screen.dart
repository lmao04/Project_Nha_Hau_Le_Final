import 'package:flutter/material.dart';

import '../audio/audio_manager.dart';
import '../game/placeholder_images.dart';
import '../settings/debug_mode.dart';
import '../settings/settings_store.dart';
import '../state/game_state.dart';
import '../text/game_strings.dart';
import '../widgets/contained_image.dart';
import '../widgets/debug_pin_dialog.dart';
import 'ui_config.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({required this.settings, this.gameState, super.key});

  final SettingsStore settings;

  final GameState? gameState;

  static const String routeName = '/settings';

  static const Color background = Color(0xFF0E141B);
  static const Color panelColour = Color(0xFF1B2838);
  static const Color textColour = Color(0xFFEDE3CC);

  static const Color debugOffColour = Color(0xFF55606B);
  static const Color debugOnColour = Color(0xFFE08A1E);

  static Route<void> route({
    required SettingsStore settings,
    GameState? gameState,
  }) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: routeName),
      builder: (context) =>
          SettingsScreen(settings: settings, gameState: gameState),
    );
  }

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late double _volume = widget.settings.masterVolume.toDouble();

  @override
  void initState() {
    super.initState();
    DebugMode.isOn.addListener(_redraw);
    languageNotifier.addListener(_redraw);
  }

  @override
  void dispose() {
    DebugMode.isOn.removeListener(_redraw);
    languageNotifier.removeListener(_redraw);
    super.dispose();
  }

  void _redraw() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _pickLanguage(GameLanguage? language) async {
    if (language == null || language == currentLanguage) {
      return;
    }
    await widget.settings.setLanguage(language);
  }

  void _slideVolume(double volume) {
    setState(() => _volume = volume);
    AudioManager.instance.setMasterVolume(volume.round());
  }

  Future<void> _keepVolume(double volume) =>
      widget.settings.setMasterVolume(volume.round());

  Future<void> _toggleDebugMode() async {
    if (DebugMode.isOn.value) {
      DebugMode.turnOff();
      return;
    }
    final unlocked = await DebugPinDialog.show(context: context);
    if (unlocked) {
      DebugMode.turnOn();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SettingsScreen.background,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: SettingsScreen.panelColour.withValues(alpha: 0.85),
        foregroundColor: SettingsScreen.textColour,
        title: Text(GameStrings.settings.text),
        leading: BackButton(onPressed: () => Navigator.of(context).pop()),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const ContainedImage(
            assetPath: PlaceholderImages.mainMenuBackground,
            imageAspectRatio: PlaceholderImages.mainMenuBackgroundAspect,
            brightness: settingsBackgroundBrightness,
          ),
          _settings(context),
        ],
      ),
    );
  }

  Widget _settings(BuildContext context) {
    final topGap = MediaQuery.paddingOf(context).top + kToolbarHeight + 16;
    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: settingsContentMaxWidth),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              settingsContentSideMargin,
              topGap,
              settingsContentSideMargin,
              24,
            ),
            children: <Widget>[
              _languageRow(),
              const SizedBox(height: 18),
              _volumeRow(),
              const SizedBox(height: 18),
              _debugModeButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String words) => Text(
    words,
    style: const TextStyle(
      fontSize: settingsTextSize,
      fontWeight: FontWeight.bold,
      color: SettingsScreen.textColour,
    ),
  );

  Widget _languageRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Flexible(child: _label(GameStrings.language.text)),
        DropdownButton<GameLanguage>(
          value: currentLanguage,
          dropdownColor: SettingsScreen.panelColour,
          style: const TextStyle(
            fontSize: settingsTextSize,
            color: SettingsScreen.textColour,
          ),
          onChanged: _pickLanguage,
          items: <DropdownMenuItem<GameLanguage>>[
            for (final language in GameLanguage.values)
              DropdownMenuItem<GameLanguage>(
                value: language,
                child: Text(language.ownName),
              ),
          ],
        ),
      ],
    );
  }

  Widget _volumeRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(child: _label(GameStrings.audio.text)),
            Text(
              '${_volume.round()}',
              style: const TextStyle(
                fontSize: settingsTextSize,
                color: SettingsScreen.textColour,
              ),
            ),
          ],
        ),
        Slider(
          value: _volume,
          min: SettingsStore.minVolume.toDouble(),
          max: SettingsStore.maxVolume.toDouble(),
          divisions: SettingsStore.maxVolume - SettingsStore.minVolume,
          label: '${_volume.round()}',
          onChanged: _slideVolume,
          onChangeEnd: _keepVolume,
        ),
      ],
    );
  }

  Widget _debugModeButton() {
    final isOn = DebugMode.isOn.value;
    return GestureDetector(
      onTap: _toggleDebugMode,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isOn
              ? SettingsScreen.debugOnColour
              : SettingsScreen.debugOffColour,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            GameStrings.debugMode.text,
            style: const TextStyle(
              fontSize: settingsTextSize,
              fontWeight: FontWeight.bold,
              color: SettingsScreen.textColour,
            ),
          ),
        ),
      ),
    );
  }
}
