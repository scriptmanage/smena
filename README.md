# Smena — Open-Source Shift Calendar

<p align="center">
  <img src="assets/icon/smena_icon.png" width="128" height="128" alt="Smena icon" />
</p>

**Smena** is a fast, offline-first, open-source shift work calendar built with Flutter for Android and iOS. Designed with a crisp OLED dark aesthetic, instant paint-mode scheduling, rotation templates, earnings & hours analytics, local shift alarms, PDF reports, and full `.ics` / JSON backup support.

**Smena** — быстрый, полностью автономный open-source календарь смен для Android и iOS на Flutter. Тёмная тема для OLED-экранов, режим рисования смен, шаблоны ротаций, расчёт часов и заработка, локальные будильники, экспорт в PDF, `.ics` и резервные копии JSON.

---

## Features / Возможности

- **OLED-first calendar views / Календарь**: Month, Week, Year, and Agenda views with weekend column shading, today marker, week numbers, event dots, and holiday markers.
- **Fast Paint Mode / Режим рисования смен**: Tap or drag across days to paint shifts, apply rotation brushes, or erase — with full stroke-grouped Undo/Redo history.
- **Custom Shift Templates & Jobs / Шаблоны смен и работы**: Multiple jobs, hourly or fixed pay, overnight shifts, unpaid breaks, overtime multipliers, shift bonuses, custom colors, icons, notes, and locations.
- **Rotation Patterns / Ротации и графики**: Ready-made presets (`2/2`, `День / Ночь / Отсыпной / Выходной`, `Сутки / трое`, `4/4`, `DuPont`, `Pitman`, `Panama`, `2-2-3`) plus custom rotation builder.
- **Reports & Earnings / Отчёты и статистика**: Period summaries by job or shift template — total shifts, gross/net hours, unpaid breaks, overtime, bonuses, and estimated earnings.
- **Events & Recurring Reminders / События**: Daily, weekly, monthly, and yearly recurring events with separate calendar visibility toggles.
- **Local Shift Alarms / Будильники смен**: Configurable per-template or default lead time before shift start using local device notifications.
- **Export & Backup / Экспорт и бэкапы**:
  - Printable **PDF** calendar & summary reports (with full Cyrillic font support)
  - Standard **`.ics`** calendar export & import
  - Full **JSON** backup & restore
  - Shared schedule exchange (JSON & QR code)
- **Bilingual / Два языка**: Full Russian (`ru`) and English (`en`) UI localization with flexible currency (`RUB`, `USD`, `EUR`, `UAH`, `BYN`, `KZT`, `GBP`) and 12h/24h time formatting.
- **100% Local & Private / Приватность**: Zero tracking, zero accounts, zero cloud lock-in. All data stays on your device.

---

## Build from Source / Сборка из исходников

### Requirements / Требования

- Flutter **3.50.1** (Dart **3.14.0**)
- Java **17** & Android SDK **36** (for Android builds)
- macOS with Xcode & CocoaPods (for iOS builds)

### Commands / Команды

```bash
flutter pub get
flutter analyze
flutter test

# Android release APK
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk

# iOS release app bundle (unsigned)
flutter build ios --release --no-codesign
```

---

## Installation & Sideloading / Установка

### Android (`.apk`)
Download `Smena-v1.0.0.apk` from the latest GitHub Actions workflow artifact (`smena-android-apk`) or build locally, transfer it to your device, and install (allowing installation from unknown sources when prompted).

### iOS (`.ipa` — unsigned)
Download `Smena-v1.0.0-unsigned.ipa` from the latest GitHub Actions workflow artifact (`smena-ios-ipa`) and install it using your preferred sideloading tool:
- **AltStore / SideStore**: Import the `.ipa` file to sign with your personal Apple ID.
- **Sideloadly**: Drag and drop `Smena-v1.0.0-unsigned.ipa` and sign to your device.
- **TrollStore** (on supported iOS versions): Open and install directly.

*(Note: Builds are signed with a debug key on Android and left unsigned on iOS for open-source distribution and personal sideloading.)*

---

## CI / CD

Every push to `main` (or manual dispatch) runs `.github/workflows/build.yml`, executing:
- `flutter pub get`, `flutter analyze`, and `flutter test`
- Unsigned iOS `.ipa` build on `macos-15` -> artifact `smena-ios-ipa`
- Release Android `.apk` build on `ubuntu-latest` -> artifact `smena-android-apk`

---

## License / Лицензия

Released under the [MIT License](LICENSE). Copyright (c) 2026 Smena Contributors.
