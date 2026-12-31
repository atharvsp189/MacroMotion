# MacroMotion

A local-first Android app for tracking nutrition, hydration, voice-logged workouts, body composition, and daily progress. Built with Flutter, Drift (SQLite), and optional bring-your-own-key Gemini integration for meal estimation, voice workout parsing, InBody OCR, and coaching.

`Package: macromotion` · `Android ID: com.macromotion.app` · `Platform: Android (Flutter)`

---

## Screenshots

<table>
  <tr>
    <td align="center"><img src="screenshots/today.jpg" width="220" alt="Today dashboard" /><br /><sub>Today</sub></td>
    <td align="center"><img src="screenshots/food.jpg" width="220" alt="Food log" /><br /><sub>Food</sub></td>
    <td align="center"><img src="screenshots/food-photo.jpg" width="220" alt="Meal photo estimate" /><br /><sub>Photo estimate</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="screenshots/workouts.jpg" width="220" alt="Workout history" /><br /><sub>Workouts</sub></td>
    <td align="center"><img src="screenshots/workout-voice.jpg" width="220" alt="Voice workout logger" /><br /><sub>Voice log</sub></td>
    <td align="center"><img src="screenshots/exercise-guide.jpg" width="220" alt="Exercise form guide" /><br /><sub>Form guide</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="screenshots/body.jpg" width="220" alt="Body measurements" /><br /><sub>Body</sub></td>
    <td align="center"><img src="screenshots/coach.jpg" width="220" alt="Coach chat" /><br /><sub>Coach</sub></td>
    <td align="center"><img src="screenshots/settings.jpg" width="220" alt="Settings and backup" /><br /><sub>Settings</sub></td>
  </tr>
</table>

## Features

- **Today** — Calorie dial (`Consumed`, `Goal`, `Workout burn`), macros, hydration quick-add, and latest workout/weight.
- **Calendar** — Monthly adherence markers and per-day summary; changing today's goal leaves past days untouched.
- **Food** — Grouped meals, text/voice/photo macro estimation, review before save, recent cache, and offline drafts.
- **Workouts** — Voice or manual logging (strength & cardio), automatic PRs, form GIF guides, and progression charts.
- **Body** — Weight, BMI, InBody OCR auto-fill, report/progress photos, and trend charts (`7D`–`All`).
- **Coach** — Chat grounded in a local live-synced `memory.md` file with one-tap saved notes.
- **Backup** — Local SQLite storage, encrypted API key, CSV exports, and full ZIP backup/restore.

## Download

Grab the latest `MacroMotion-v*.apk` from the repository's **Releases** tab on GitHub and install it on Android. Each user adds their own Gemini API key in **Settings → Gemini & speech**.

## Tech Stack

| Layer | Package |
| --- | --- |
| UI & Framework | Flutter (`material_ui`), `google_fonts` (Inter + JetBrains Mono), `lucide_icons_flutter` |
| State & Routing | `flutter_riverpod`, `go_router` |
| Local Database | `drift`, `sqlite3_flutter_libs` |
| Charts & Calendar | `fl_chart`, `table_calendar` |
| Voice & Media | `record`, `speech_to_text`, `image_picker`, `permission_handler` |
| Security & Backup | `flutter_secure_storage`, `csv`, `archive`, `share_plus`, `file_picker` |
| AI Integration | Gemini REST API via `http` (bring your own key) |

## Project Structure

```text
lib/
├── app/                     # Theme, tokens, GoRouter routes, bottom navigation shell
├── config/                  # Default LLM / STT config (llm_config.dart)
├── core/
│   ├── ai/                  # Gemini REST client, prompts, JSON models
│   ├── backup/              # CSV exports & full ZIP backup/restore
│   ├── db/                  # Drift schema, migrations, seed exercise catalog
│   ├── memory/              # Local memory.md sync & coach chat history
│   ├── security/            # Encrypted API key storage (flutter_secure_storage)
│   ├── units/               # Metric formatting, BMI, Epley 1RM, alias matching
│   └── widgets/             # Shared cards, dial, bars, segmented control, empty states
└── features/
    ├── body_comp/           # Measurements, InBody OCR, photo attachments, trend charts
    ├── calendar/            # Monthly adherence calendar & day summary
    ├── dashboard/           # Today overview
    ├── nutrition/           # Daily food log, estimate/recent/manual sheets, water
    ├── settings/            # Profile, goals, Gemini & speech config, backup, Coach/Notes
    └── workouts/            # History, exercises, form GIF guides, voice & manual editors
```

## Getting Started

### Prerequisites

- Flutter SDK (`^3.14.4` Dart constraint; tested on Flutter 3.50.4)
- Android SDK and a connected Android device or emulator

### Install & Generate Code

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

### Run

```bash
flutter run
```

### Build Debug APK

```bash
flutter build apk --debug
```

The APK is output to `build/app/outputs/flutter-apk/app-debug.apk`.

## API Key & Configuration

The app works offline for manual logging, history, charts, and backups. To enable meal estimation, voice transcription/parsing, InBody OCR, and Coach chat, add a Gemini API key in **Settings → Gemini & speech** (stored encrypted via `flutter_secure_storage`).

Key resolution priority:
1. Key saved in **Settings → Gemini & speech** (encrypted on device)
2. `--dart-define=GEMINI_API_KEY=your_key_here`
3. Default value in [`lib/config/llm_config.dart`](lib/config/llm_config.dart)

Default models, temperature, timeout, and audio settings are defined in [`lib/config/llm_config.dart`](lib/config/llm_config.dart) and can be overridden in Settings.

> Never commit a real API key to source control.

## Checks & Tests

```bash
flutter analyze --no-fatal-infos
flutter test
```

## Documentation

- [Design Notes & System](docs/design_notes.md)
- [Functional & UI Specifications](docs/specs.md)
- [Database Schema](docs/database_schema.md)
- [Gemini Prompts & JSON Schemas](docs/gemini_prompts.md)
- [Implementation Plan](docs/implementation_plan.md)
- [Decision Log](docs/decision_log.md)

## Attribution & Notes

- Built-in exercise form GIF URLs reference [`hasaneyldrm/exercises-dataset`](https://github.com/hasaneyldrm/exercises-dataset) (media © Gym visual — review licensing before any public store release). Custom exercises and `Rowing Machine` support local gallery uploads or custom URLs.
- All user data, photos, and notes remain on device unless explicitly exported or sent to the configured Gemini API endpoint.
