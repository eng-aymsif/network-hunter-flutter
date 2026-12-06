# Changelog

All notable changes to **Network Hunter Flutter** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [v2.1.0] - 2026-12-06

### Added
- **Custom Alert Sounds & Vibration**: Independent success/error sound URI picker, volume slider, mute switch, and vibration toggle across Android native service and Settings UI.
- **Sequential & Single Card Availability Checker**: Verify saved cards directly via `HunterEngine.checkCardsAvailability` with transient error retries, clean session logout, and zero side effects on hunt counters.
- **Cross-Platform Excel Import/Export with Preview**: Dedicated `cards_excel_codec.dart` and `settings_excel_codec.dart` with native `.xlsx` file pickers on Android, Windows, and Web, plus pre-import validation previews.
- **Card Availability & Notes**: Added `isAvailable` field to `CardModel`, available/unavailable counters and filters in `CardsTab`, and optional `enableCardNotes` toggle in settings.
- **Task Lifecycle & Back Navigation**: Android `singleTask` launch mode, `stopWithTask="true"` cleanup in `HunterForegroundService`, and `PopScope` minimize-to-background while hunting or paused.
- **GitHub & Repository Infrastructure**: Bilingual `README.md`, `CHANGELOG.md`, Flutter CI workflow (`.github/workflows/ci.yml`), and PR/Issue templates.

### Changed
- Bumped application version to `2.1.0+4` in `pubspec.yaml`.
- Standardized Git branch model to `main`, `develop`, `version-1`, and `version-2`.

---

## [v2.0.0] - 2026-12-05

### Added
- **Multi-Platform Support (Windows Desktop, Web & Android)**: Responsive Master-Detail UI, platform environment abstractions, Windows PowerShell MAC/cache unban, and offline WIL/CMake desktop build scripts.
- **Auto-Login Queue**: Priority queue for hunted cards with drag-and-drop ordering, conditional third sub-tab, and dual captive portal detection.
- **Public Excel Export & Manual Logout**: Export Excel files directly to `Download/Network_Hunter` with details dialog, plus manual logout and cache/cookies purge controls.
- **Developer Hub**: Social media links, official Telegram QR, and all-in-one QR hub.

### Fixed
- Resolved hanging stop process with interruptible delays, strict WebView timeouts, and fail-safe stop watchdog.
- Fixed Web browser online status detection and persistent Web device ID.
- Fixed Android startup crash by removing multi-isolate Hive conflicts and consolidating on native `HunterForegroundService`.

---

## [v1.1.0] - 2026-12-01

### Added
- **Frappe Backend Subscription System**: Splash screen verification, pending/stopped states, quota enforcement, read-only subscription details in settings, and offline license fallback.
- **Security & Version Controls**: Anti-downgrade prevention, force-update screen, and device clock anti-tamper checks.
- **Real-Time Tested Cards Updates**: Live updates in tested cards list and responsive UI improvements.

### Changed
- Bumped application version to `1.1.0+2`.

---

## [v1.0.0] - 2026-11-28

### Added
- **Core Captive Portal Engine**: Dynamic JS injection, state machine, dynamic `delayBetween` enforcement to prevent MikroTik bans.
- **Hive NoSQL Storage**: Migrated local storage from SQLite to Hive with TypeAdapters.
- **Background Service & Android 14 Support**: Foreground service, WakeLocks, brand shield notification icons across densities, Wi-Fi `NetworkCallback`, and battery optimization flow.
- **Modern UI & Cards Management**: Animated bottom navigation dock, Cairo font theme, TabBar for hunted & tested cards with `PaginatedDataTable`, Excel export (`status_logs_v2.xlsx`), formatted text sharing, and Developer Info tab.

[v2.1.0]: https://github.com/eng-aymsif/network-hunter-flutter/compare/v2.0.0...v2.1.0
[v2.0.0]: https://github.com/eng-aymsif/network-hunter-flutter/compare/v1.1.0...v2.0.0
[v1.1.0]: https://github.com/eng-aymsif/network-hunter-flutter/compare/v1.0.0...v1.1.0
[v1.0.0]: https://github.com/eng-aymsif/network-hunter-flutter/releases/tag/v1.0.0
