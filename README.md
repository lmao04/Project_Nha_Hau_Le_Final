# Nha Hau Le

A real-time strategy game with pause. Flutter + Flame, Android, landscape.

## Stages

- Stage 1 — menu, base and music — Done ✅
- Stage 2 — Earn Gold minigame — Done ✅
- Stage 3 — Raise Army and the permanent army — Done ✅
- Stage 4 — deployment screen — Done ✅
- Stage 5 — real-time battle: movement, combat, sieges, win and loss — Done ✅
- Stage 6 — campaign 1 AI — Done ✅
- Stage 7 — title screen and Campaign Selection — Done ✅
- Stage 8 — defensive siege — Done ✅
- Stage 9 — campaign 2 AI — Done ✅
- Stage 10 — campaign 2 wired in — Done ✅
- Stage 11 — no retreat from a siege, real Game Over — Done ✅
- Stage 12 — stairs and Ladder pathfinding — Done ✅
- Stage 13 — campaign 3: foundation — Done ✅
- Stage 14 — campaign 3: economy and attack trigger — Done ✅
- Stage 15 — campaign 3: counter-building — Done ✅
- Stage 16 — attacking AI: siege behaviour — Done ✅
- Stage 17 — attacking AI: campaign 3 — Done ✅
- Stage 18 — campaign 3 garrison: the wall — Done ✅
- Stage 19 — campaign 3 garrison: active tactics — Done ✅
- Stage 20 — thinking garrison, campaigns 1 and 2 — Done ✅
- Stage 21 — the flow around a battle — Done ✅
- Stage 22 — settings, language, volume, Debug Mode — Done ✅
- Polish — grid pathfinding and line of sight — Done ✅
- Polish — introduction screen and artwork — Done ✅
- Polish — credit roll, skip and background fade — Done ✅
- Polish — audio: a track for every screen and event — Done ✅

## Running it

```
flutter pub get
flutter run
flutter build apk
```

## Checks

```
flutter analyze
flutter test
```

## Where things are

| Path | What it holds |
|---|---|
| `lib/` | All the game code |
| `lib/main.dart` | Start-up |
| `lib/screens/` | The screens |
| `lib/battle/` | Battle rules, pathfinding, castles, AI |
| `lib/state/` | Campaign state and the per-campaign AI |
| `lib/army/` | Unit types, prices, the roster |
| `lib/game/` | Flame drawing and the Earn Gold minigame |
| `lib/audio/` | Music tracks and the audio manager |
| `lib/text/game_strings.dart` | Every text, Vietnamese and English |
| `lib/battle/battle_config.dart` | Battle numbers (clocks, damage, health, ranges) |
| `lib/army/unit_prices.dart` | Prices and damage multipliers |
| `lib/audio/audio_tracks.dart` | The music file names |
| `assets/audio/` | The 5 music files |
| `assets/images/` | The pictures |
| `test/` | All the tests |
| `pubspec.yaml` | Dependencies and asset folders |
