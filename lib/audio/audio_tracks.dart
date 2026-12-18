enum MusicTrack {
  mainMenu('main_menu.mp3'),

  baseAndGold('base_and_gold.mp3'),

  battleEarly('battle_early.mp3'),

  battleLate('battle_late.mp3'),

  gameOverCredits('game_over_credits.wav');

  const MusicTrack(this.fileName);

  final String fileName;
}

const double musicVolume = 0.6;

enum SoundEffect {
  placeholder('main_menu.mp3');

  const SoundEffect(this.fileName);

  final String fileName;
}
