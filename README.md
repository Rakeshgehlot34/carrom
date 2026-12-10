# Carrom (`carrom_game`)

A responsive, single-board Android Carrom game built with **Flutter**, **Flame**, **Forge2D**, and **Riverpod**, featuring **vs Computer**, **2 Players**, and **Team (2v2)** modes, a pure-Dart rules engine, a 30-second turn timer, unlockable profile trophies, and an automated Android release pipeline.

---

## Features

- **Three Multiplayer Modes + Solo Practice Drills**:
  - **2 Players** (`GameMode.twoPlayer`): Pass-and-play on opposite ends of one portrait device (Player 1 at bottom, Player 2 at top with 180°-rotated HUD).
  - **vs Computer** (`GameMode.vsComputer`): Player 1 plays against the tactical `ComputerShotSolver` with selectable **Easy / Medium / Pro** difficulty tiers (`ComputerDifficulty`) — computed locally from board geometry with no external APIs.
  - **Team (2v2)** (`GameMode.team`): Two teams of two players rotating seats sequentially across sides (`A1 -> B1 -> A2 -> B2 -> A1`) while preserving extra turns on scoring shots.
  - **Practice Drills** (`CarromChallenges`): 6 curated solo trick-shot drills with 0–18 star progression and optional live tactical **Hint** trajectories.
- **Rulesets, Formats & Complete Pure-Dart Rules Engine (`lib/game/logic/rules_engine.dart`)**:
  - Switch between **Freestyle Points** (`White = 20`, `Black = 10`, `Queen = 50`) and **Classic Black & White** (`+1` per assigned coin, `+3` Queen bonus, first to clear all 9 own coins with Queen covered wins).
  - Play **Single Match** or **Best of 3** series (`MatchFormat.bestOfThree`), automatically persisting settled boards via **Resume Saved Match** on the Home screen.
  - 19-coin hexagonal break rack (1 Queen, 9 White, 9 Black); **Rematch / Next Round** alternates first breaker and swaps coin colors.
  - Queen cover workflow (`pendingCover` -> covered on own-coin pocket on same or immediate next shot, otherwise returned to center).
  - Foul detection (striker pocketed, striker off-board, or 3rd consecutive timeout) with most-recent own-coin return or flat penalty when no own coin has been pocketed.
  - Last-own-coin rule (returns if the Queen is still unresolved) and non-foul center return for coins knocked off the board.
- **Aim Optics, Drop FX & Tactile Baseline Rail**:
  - Swept-circle `AimOptics` previews ghost impact rings, coin deflection vectors, and mirror cushion reflections (`AimIndicator`), paired with pocket suction/floating score animations (`PocketDropEffectComponent`, `FloatingScorePopup`), break sparkles, and foul/Queen chimes.
  - Tactile baseline **Striker Rail** below the board + **Bottom-Edge Aim Assist** (`compactEdgeAimAssist`) & live side power rail keep aiming comfortable on compact phones.
- **Realistic Forge2D Physics & 60% Pocket Capture (`lib/game/logic/pocket_physics.dart`)**:
  - Fixed-timestep (`60 Hz`, 4 sub-steps) physics with continuous collision detection (`isBullet = true`) on the striker and nonlinear shot power curve (`1.65`).
  - Geometric circular area overlap calculation requires at least **60%** (`pocketMinEnterFraction = 0.60`) of a coin or striker inside a pocket pit before it drops, allowing fast rim skims (`60%–78%` above `8.5` m/s moving outward) instead of false rim captures.
- **30-Second Turn Timer & Responsive Portrait HUD**:
  - Game-loop `TurnTimer` (`30.0 s`) pauses while pieces move, in pause/result overlays, and during Android lifecycle backgrounding.
  - Visual countdown warning at `10 s` (orange) and critical pulse + light haptic ticks under `5 s`; cancels active aim cleanly on timeout.
  - Adaptive square board (`BoardLayoutMetrics`) inside `SafeArea` tested from compact phones (`360x640`) to tablets (`600x1024`).
- **Home, Leaderboard, Rules, Settings & Progression**:
  - Stylized dark wood Home screen with animated Logo 1 crest, **Resume Saved Match** banner, player setup modal (Ruleset, Format, CPU Difficulty, P2 color swatch), Practice Drills hub, local Leaderboard with **Head-to-Head Rivalries**, card-based How to Play / Rules screen synced directly from `GameConstants`, persistent `shared_preferences` Settings, Pause Menu, and win-milestone profile trophies (`Starter`, `Stage 1`–`Stage 7`).

---

## Prerequisites

Install and configure the following tools before building or running the project:

1. **Flutter SDK & Dart SDK** (Dart constraint: `^3.13.4` in [pubspec.yaml](pubspec.yaml))
2. **Java Development Kit (JDK) 17** (`JavaVersion.VERSION_17` configured in [android/app/build.gradle.kts](android/app/build.gradle.kts); also provides `keytool` for release keystore generation)
3. **Android SDK & Platform Tools** (`minSdk = 24` / Android 7.0+; `compileSdk`, `targetSdk`, and `ndkVersion` resolved by the Flutter Gradle plugin, AGP `9.1.0`, Kotlin `2.4.0`, Gradle `9.3.1`)
4. **Bash** (Linux, macOS, or Git Bash on Windows) to run `./build_apk.sh`
5. **ADB (`adb`)** *(optional for builds, required for `flutter run` and `./build_apk.sh --install`)*

---

## Quick Start (Step-by-Step)

1. **Enter the Flutter project root** (where `pubspec.yaml` resides):
   ```bash
   cd carrom_game
   ```

2. **Verify your Flutter & Android toolchain**:
   ```bash
   flutter doctor -v
   ```
   Ensure Android toolchain licenses are accepted (`flutter doctor --android-licenses` if prompted).

3. **Install dependencies**:
   ```bash
   flutter pub get
   ```

4. **Run static analysis and the automated test suite**:
   ```bash
   flutter analyze
   flutter test
   ```

5. **Launch on a connected Android device or emulator**:
   ```bash
   adb devices
   flutter run
   ```

---

## Controls & Rules Summary

### How to Shoot
1. **Position**: Slide horizontally along your baseline band (or tap within the baseline) to place the striker in a non-overlapping spot.
2. **Aim & Power**: Drag backward from the striker to display the aim guide and curved shot power (`minShotSpeed = 2.8` to `maxShotSpeed = 31.0` m/s, scaled by user Shot Sensitivity `0.6x–1.6x`).
3. **Cancel**: Drag back inside the striker's cancel radius (`0.28` world units) and release to abort the shot without losing your turn.

### Scoring & Rule Highlights (`lib/core/constants.dart`)
| Rule / Event | Value / Behavior |
| --- | --- |
| White Coin | `+20` points (9 total) |
| Black Coin | `+10` points (9 total) |
| Queen (covered) | `+50` points (requires pocketing own coin on same or immediate next shot) |
| Foul (no own coin to return) | `-10` flat penalty, turn switches |
| Foul (with pocketed own coin) | Most recent own coin returns to board center; its points deducted |
| Score Floor | Never drops below `0` (`minScore = 0`) |
| Turn Timer | `30 s` per shot; `3` consecutive timeouts trigger a foul |
| Pocket Threshold | `>= 60%` piece area inside pocket (`>= 78%` guarantees drop) |

### Unlockable Trophy Stages (`lib/core/profile_trophies.dart`)
| Stage | Title | Wins Required |
| --- | --- | --- |
| Starter | User Icon | `0` |
| Stage 1 | Striker Emblem | `1` |
| Stage 2 | Break Master | `3` |
| Stage 3 | Royal Queen Shield | `5` |
| Stage 4 | Grandmaster Crest | `10` |
| Stage 5 | Veteran Striker | `25` |
| Stage 6 | Master Champion | `50` |
| Stage 7 | Carrom Legend | `100` |

Leaderboard also tracks **Skill & Mode Milestones** (`Queen Collector`, `Computer Slayer`, `Team Captain`, `Clean Sweep`, `Hot Streak`) and allows previewing and equipping unlocked trophy icons directly alongside the dedicated **User Profile** screen (accessible from the Home profile menu and **Settings & Rules**), which includes saved player/team names, unlockable avatar frames, board wood themes, striker skins, head-to-head records, and recent match history (`maxMatchHistoryEntries = 10`).

---

## Android Release Signing Setup

If `android/key.properties` is absent, [android/app/build.gradle.kts](android/app/build.gradle.kts) automatically falls back to the debug signing key for `release` builds so local testing works out of the box. For distributable or Play Store releases, configure an upload keystore using **either** method below.

### Option A: Interactive setup via `build_apk.sh`
Run `./build_apk.sh` in an interactive terminal without `android/key.properties`. The script offers to invoke `keytool`, create `android/app/upload-keystore.jks`, write `android/key.properties` (`chmod 600`), and verify `.gitignore` entries.

### Option B: Manual setup
1. Generate an upload keystore:
   ```bash
   keytool -genkeypair -v \
     -keystore android/app/upload-keystore.jks \
     -keyalg RSA \
     -keysize 2048 \
     -validity 10000 \
     -alias upload
   ```
2. Create `android/key.properties` (already ignored by `.gitignore`):
   ```properties
   storePassword=YOUR_STORE_PASSWORD
   keyPassword=YOUR_KEY_PASSWORD
   keyAlias=upload
   storeFile=upload-keystore.jks
   ```
3. Protect credentials locally:
   ```bash
   chmod 600 android/key.properties
   ```

---

## Automated Build Script (`build_apk.sh`)

Run all commands from the `carrom_game/` root directory. Make the script executable once if needed:
```bash
chmod +x build_apk.sh
```

### What `./build_apk.sh` Does Step-by-Step
1. Checks `pubspec.yaml`, `flutter`, `java`, and optional `adb` (prints tool versions).
2. Optionally increments `+build` in `pubspec.yaml` when `--version-bump [N]` is supplied.
3. Cleans artifacts (`flutter clean` and deletes `build/`, `.dart_tool/`, `android/.gradle/`, `android/app/build/`) and removes `pubspec.lock` when upgrading.
4. Upgrades Flutter SDK (optional interactive prompt, or forced with `-y`/`--yes`) and runs `flutter pub upgrade --major-versions`, `flutter pub get`, `flutter pub outdated`, and `build_runner` if declared.
5. Runs non-fatal `flutter doctor -v`, strict `flutter analyze`, and `flutter test`.
6. Configures release signing from `android/key.properties` (or interactive prompt / debug fallback).
7. Builds the requested Android artifact (with `--obfuscate --split-debug-info=build/symbols --tree-shake-icons` in `--release` mode) and retries once after `(cd android && ./gradlew clean)` if Gradle fails.
8. Copies final artifacts to `./dist/` named `carrom_game_v<version>+<build>_<yyyymmdd_HHMM>[_<abi>][-debug].{apk,aab}`, prints file size & SHA-256, and optionally installs via `adb install -r` when `--install` is passed.

### Supported Flags
| Flag | Description |
| --- | --- |
| `--apk` | Build a single universal APK *(default)* |
| `--split` | Build per-ABI split APKs (`--split-per-abi`) |
| `--aab` | Build an Android App Bundle (`.aab`) for Play Store |
| `--debug` | Build a debug variant instead of release |
| `--no-upgrade` | Skip Flutter SDK & pub dependency upgrades (`flutter pub get` only) |
| `--install` | Install built APK(s) on a connected device via `adb` |
| `--version-bump [N]` | Increment `pubspec.yaml` build number by `N` *(default `+1`)* |
| `-y`, `--yes` | Automatically confirm `flutter upgrade --force` without prompting |
| `-h`, `--help` | Print script usage and examples |

### Build Examples
```bash
# Clean, upgrade dependencies, test, and build obfuscated release APK into ./dist/
./build_apk.sh

# Fast reproducible release build without upgrading SDK/packages, then install via ADB
./build_apk.sh --no-upgrade --install

# Bump build number (+1) and produce per-ABI split release APKs
./build_apk.sh --split --version-bump

# Non-interactive CI/CD style App Bundle build
./build_apk.sh --aab --no-upgrade

# Manual Flutter build equivalents
flutter build apk --debug
flutter build apk --release --obfuscate --split-debug-info=build/symbols --tree-shake-icons
```

---

## Automated Tests

Run all unit, physics, game-flow, and responsive widget tests:
```bash
flutter test
```

| Test File | Coverage |
| --- | --- |
| [test/rules_engine_test.dart](test/rules_engine_test.dart) | Rack generation, Freestyle & Classic B&W scoring, Best-of-3 series, Queen rules, fouls, `GameState` & `SavedMatchSnapshot` JSON |
| [test/rules_test.dart](test/rules_test.dart) | `ScoreManager` bounds and constants alignment |
| [test/physics_test.dart](test/physics_test.dart) | Forge2D collisions, damping, and 60% pocket overlap geometry (`PocketPhysics`) |
| [test/computer_player_test.dart](test/computer_player_test.dart) | `ComputerShotSolver` tactical shots & Easy/Medium/Pro difficulty tiers |
| [test/aim_optics_test.dart](test/aim_optics_test.dart) | Swept-circle coin deflection and mirror cushion reflection math (`AimOptics`) |
| [test/challenges_test.dart](test/challenges_test.dart) | Practice Drills geometry bounds, star evaluation, and Head-to-Head `RivalRecord` persistence |
| [test/team_mode_test.dart](test/team_mode_test.dart) | 2v2 seat sequence (`A1 -> B1 -> A2 -> B2`), extra turns, and validation |
| [test/game_flow_test.dart](test/game_flow_test.dart) | End-to-end turn flow, drop FX, Striker Rail sync, Drill hints, and Resume persistence |
| [test/widget_test.dart](test/widget_test.dart) | Home, Resume, Drills, Leaderboard Rivalries, Result breakdown & multi-resolution layout checks |

---

## Project Structure

```text
carrom_game/
├── android/                        # Kotlin/Gradle Android host (minSdk 24, JDK 17)
│   └── app/build.gradle.kts        # Signing config & release fallback
├── assets/
│   ├── audio/                      # Collision, pocket drop, foul, Queen cover & win WAV SFX
│   └── images/                     # App logo + unlockable trophy artwork
├── design/home/                    # Home UI design mockups (home_FINAL.png)
├── lib/
│   ├── core/
│   │   ├── challenges.dart         # Curated 6-drill solo practice catalog & star evaluator
│   │   ├── constants.dart          # Ratios, physics, rules, timer & trophy milestones
│   │   ├── layout.dart             # Responsive SafeArea board & HUD geometry
│   │   ├── profile_trophies.dart   # Trophy stage catalog, swatches & RivalRecord models
│   │   ├── settings.dart           # Riverpod + shared_preferences state & match resume
│   │   └── theme.dart              # Wood, brass, coin & HUD color palette
│   ├── game/
│   │   ├── carrom_game.dart        # Flame/Forge2D world, input, timer & audio wiring
│   │   ├── components/             # Board, Coin, Pocket, Striker, AimIndicator, PocketDrop
│   │   └── logic/                  # rules_engine.dart, pocket_physics.dart, aim_optics.dart,
│   │                               # computer_player.dart, turn_manager.dart, score_manager.dart
│   ├── ui/                         # Home, Game, HUD, Challenges, Leaderboard, Profile,
│   │   └── widgets/                # Rules, Settings, PauseMenu, ResultDialog & custom buttons
│   ├── app.dart
│   └── main.dart
├── test/                           # Rules, physics, AI solver, team & widget tests
├── build_apk.sh                    # Automated Android clean/test/sign/build script
└── pubspec.yaml
```

---

## Tunable Constants ([lib/core/constants.dart](lib/core/constants.dart))

| Constant | Value | Description |
| --- | --- | --- |
| `worldBoardSize` | `10.0` | Forge2D logical board dimension (world units / m) |
| `coinRadiusRatio` | `0.0325` | Coin radius relative to `boardSize` |
| `strikerRadiusRatio` | `0.043` | Striker radius relative to `boardSize` |
| `pocketRadiusRatio` | `0.049` | Corner pocket radius relative to `boardSize` |
| `pocketMinEnterFraction` | `0.60` | Minimum 60% piece overlap area to drop into pocket |
| `pocketDeepEnterFraction` | `0.78` | Overlap threshold guaranteeing capture regardless of speed |
| `pocketFastRimOutSpeed` | `8.5` | Outward speed (m/s) allowing 60%–78% rim skims |
| `coinRestitution` / `strikerRestitution` / `wallRestitution` | `0.72` / `0.80` / `0.75` | Disc and cushion bounciness |
| `boardLinearDamping` | `2.05` | Surface powder friction damping |
| `coinDensity` / `strikerDensity` | `1.0` / `2.3` | Piece relative density |
| `powerCurveExponent` | `1.65` | Pull-to-power curve (`>1` = finer low-power control) |
| `minShotSpeed` / `maxShotSpeed` | `2.8` / `31.0` | World-space shot speed range (m/s) |
| `turnTimeSeconds` / `lowTimeThreshold` / `criticalTimeThreshold` | `30.0` / `10` / `5` | Turn timer duration and warning/critical thresholds |

---

## Troubleshooting

- **Gradle Lint / R8 or artifact download failures during release build**:
  Run a clean Gradle reset before retrying (already automated on first failure inside `./build_apk.sh`):
  ```bash
  cd android && ./gradlew clean && cd ..
  ./build_apk.sh --no-upgrade
  ```
- **Offline or CI builds**:
  Use `./build_apk.sh --no-upgrade` to skip `flutter upgrade --force` prompts and keep `pubspec.lock` pinned.
- **No device detected for `--install` or `flutter run`**:
  Ensure USB debugging is enabled on the phone and `adb devices` lists `device` (not `unauthorized` or `offline`).
- **Missing `keytool`**:
  Install a full JDK 17 package so `keytool` is in `PATH` before generating `android/app/upload-keystore.jks`.
