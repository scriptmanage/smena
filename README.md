# Smena — Open-Source Shift Calendar

<p align="center">
  <img src="assets/icon/smena_icon.png" width="128" height="128" alt="Smena icon" />
</p>

**Smena** is a fast, offline-first, open-source shift work calendar built with Flutter for Android and iOS. Designed with a crisp OLED dark aesthetic, instant paint-mode scheduling, rotation templates, earnings & hours analytics, local shift alarms, PDF reports, `.ics` / JSON backups, native home screen widgets, optional self-hosted sync, and AI / bulk multi-year schedule import.

**Smena** — быстрый, автономный open-source календарь смен для Android и iOS на Flutter. Тёмная тема для OLED-экранов, режим рисования смен, шаблоны ротаций, расчёт часов и заработка, локальные будильники, экспорт в PDF и `.ics`, нативные виджеты на рабочий стол, опциональная синхронизация через собственный сервер и массовый импорт графиков на 1–3 года (в том числе из ИИ).

---

## Features / Возможности

- **OLED-first calendar views / Календарь**: Month, Week, Year, and Agenda views with weekend column shading, today marker, week numbers, event dots, and holiday markers.
- **Fast Paint Mode / Режим рисования смен**: Tap or drag across days to paint shifts, apply rotation brushes, or erase — with full stroke-grouped Undo/Redo history.
- **Custom Shift Templates & Jobs / Шаблоны смен и работы**: Multiple jobs, hourly or fixed pay, overnight shifts, unpaid breaks, overtime multipliers, shift bonuses, custom colors, icons, notes, and locations.
- **Rotation Patterns / Ротации и графики**: Ready-made presets (`2/2`, `День / Ночь / Отсыпной / Выходной`, `Сутки / трое`, `4/4`, `DuPont`, `Pitman`, `Panama`, `2-2-3`) plus custom rotation builder.
- **Home Screen Widgets (Android & iOS) / Виджеты на рабочий стол**:
  - **Week (4×2 / Medium)**: Hero 7-day strip with weekend column shading, white today capsule, auto-contrast shift pills, optional shared friend schedules, and `<` / `>` week navigation.
  - **Small (2×2)**: Compact upcoming shifts card.
  - **Month (4×4 / Large)**: Full month overview grid with prev/next month controls.
  - Live widget preview, background opacity slider, and shared-schedule toggle right inside Settings.
- **Optional Self-Hosted Sync Server / Собственный сервер синхронизации** ([`server/`](server/README.md)):
  - Zero-dependency Python 3 stdlib server (`server/smena_server.py`) with SQLite WAL storage, Bearer API key auth, salted SHA-256 workspace secrets, gzip transport, and optimistic locking.
  - Works seamlessly over HTTP/HTTPS (LAN or VPS). Transfer server config between phones via `SMENA_SRV1:` QR code or text snippet.
  - Includes hardened `systemd` unit (`server/smena-sync.service`) and bilingual self-hosting guide.
- **AI & Multi-Year Bulk Schedule Import / Импорт графиков (1–3 года / ИИ)** ([`templates/`](templates/SCHEDULE_IMPORT_GUIDE.md)):
  - Copy-ready AI prompt for generating structured `smena-schedule-v1` JSON directly from ChatGPT, Claude, or Gemini.
  - Supports multi-year repeating `rules`, explicit `days` overrides (including `null` to clear holidays), UTF-8/BOM CSV, `.ics`, and full `.smena` backups with live preview and conflict modes (`replaceRange`, `merge`, `replaceAll`).
  - Ships with ready-made examples (`example_1year_2x2.json`, `example_3years_pattern.json`, `example_schedule.csv`) and a zero-dependency Python generator (`templates/generate_schedule.py`).
- **Reports & Earnings / Отчёты и статистика**: Period summaries by job or shift template — total shifts, gross/net hours, unpaid breaks, overtime, bonuses, and estimated earnings.
- **Events & Recurring Reminders / События**: Daily, weekly, monthly, and yearly recurring events with separate calendar visibility toggles.
- **Local Shift Alarms / Будильники смен**: Configurable per-template or default lead time before shift start using local device notifications.
- **Export & Backup / Экспорт и бэкапы**: Printable **PDF** reports (with Cyrillic font support), **`.ics`** calendar export & import, full **JSON** backups, and shared schedule exchange (JSON & QR code).
- **Bilingual & Private / Два языка и приватность**: Full Russian (`ru`) and English (`en`) UI with flexible currency (`RUB`, `USD`, `EUR`, `UAH`, `BYN`, `KZT`, `GBP`) and 12h/24h time formatting. Zero tracking, zero mandatory accounts — sync is 100% optional and self-hosted.

---

## Build from Source / Сборка из исходников

### Requirements / Требования

- Flutter **3.50.1** (Dart **3.14.0**)
- Java **17** & Android SDK **36** (for Android builds)
- macOS with Xcode & CocoaPods (for iOS builds with WidgetKit extension)

### Commands / Команды

```bash
flutter pub get
flutter analyze
flutter test

# Android release APK
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk

# iOS release app bundle (unsigned, with SmenaWidgets extension)
ruby ios/scripts/add_widget_target.rb
flutter build ios --release --no-codesign
```

---

## Installation & Sideloading / Установка

### Android (`.apk`)
Download `Smena-v1.1.0.apk` from the latest GitHub Actions workflow artifact (`smena-android-apk`) or build locally, transfer it to your device, and install (allowing installation from unknown sources when prompted).

### iOS (`.ipa` — unsigned)
Download `Smena-v1.1.0-unsigned.ipa` from the latest GitHub Actions workflow artifact (`smena-ios-ipa`) and install it using your preferred sideloading tool:
- **AltStore / SideStore**: Import the `.ipa` file to sign with your personal Apple ID (AltStore/SideStore handle app-group entitlements for `SmenaWidgets`).
- **Sideloadly**: Drag and drop `Smena-v1.1.0-unsigned.ipa` and sign to your device.
- **TrollStore** (on supported iOS versions): Open and install directly.

*(Note: Builds are signed with a debug key on Android and left unsigned on iOS for open-source distribution and personal sideloading.)*

---

## CI / CD

Every push to `main` (or manual dispatch) runs `.github/workflows/build.yml`, executing:
- Python syntax checks (`server/smena_server.py`, `templates/generate_schedule.py`)
- `flutter pub get`, `flutter analyze`, and `flutter test`
- Unsigned iOS `.ipa` build with `SmenaWidgets.appex` verification on `macos-latest` -> artifact `smena-ios-ipa`
- Release Android `.apk` build on `ubuntu-latest` -> artifact `smena-android-apk`

---

## License / Лицензия

Released under the [MIT License](LICENSE). Copyright (c) 2026 Smena Contributors.
