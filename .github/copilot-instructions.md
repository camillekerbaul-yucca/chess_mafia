### Quick context
- Repo type: Flutter app (mobile + desktop folders present).
- Primary code areas: UI widgets in `lib/widgets`, domain logic in `lib/models`.
## Purpose
Short guidance for AI coding agents contributing to this Flutter repo.

**Big picture**
- **Single app**: entry at [lib/main.dart](lib/main.dart#L1). UI screens live in `lib/screens`; main UI widgets are in [lib/widgets](lib/widgets).
- **Domain vs UI**: domain logic sits in [lib/models/chess_game.dart](lib/models/chess_game.dart#L1). `ChessGame` is a thin wrapper over `package:chess` exposing methods like `makeMove(from,to)` and `pgn`.

**Key patterns & concrete notes**
- **Local state-first**: components manage their own state (e.g., `ChessClock` stores white/black time internally). Avoid introducing global state stores unless necessary.
- **Timer lifecycle**: `ChessClock` starts a periodic `Timer` in `initState` and relies on a `whiteTurn` prop. When changing behavior, ensure `didUpdateWidget` and `dispose` are handled to avoid duplicate timers or missed turn switches (see [lib/widgets/chess_clock.dart](lib/widgets/chess_clock.dart#L1)).
- **Synchronous game API**: `ChessGame` uses synchronous methods (no streams) — tests and callers expect immediate returns (e.g., `makeMove("e2","e4")` → bool).
- **Null-safety & lints**: project uses Dart >=3 and `flutter_lints` (see [pubspec.yaml](pubspec.yaml#L1)). Preserve null-safety and lint rules.

**Build & run (commands you will use)**
```bash
flutter pub get
flutter run -d windows   # desktop during development on Windows
flutter run -d <device>  # Android device/emulator
flutter test             # runs unit/widget tests
```
Android Gradle build (Windows):
```powershell
cd android
..\gradlew.bat assembleDebug
```

**Files to inspect when changing behavior**
- App entry & navigation: [lib/main.dart](lib/main.dart#L1) and [lib/screens/game_screen.dart](lib/screens/game_screen.dart#L1).
- Game logic: [lib/models/chess_game.dart](lib/models/chess_game.dart#L1).
- Clock UI and timing: [lib/widgets/chess_clock.dart](lib/widgets/chess_clock.dart#L1).
- Dependencies & SDK: [pubspec.yaml](pubspec.yaml#L1).

**Common pitfalls for PRs**
- Adding timers: ensure `dispose()` cancels timers and `didUpdateWidget` reacts to prop changes.
- State flow: prefer small, local changes; avoid global state unless the feature requires cross-screen synchronization.
- Lints: run `flutter analyze` and `flutter test` before pushing.

If you want this expanded to include CI, commit conventions, or specific test examples, tell me which area to expand.

