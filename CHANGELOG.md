# Changelog

All notable changes to **Network Hunter Flutter** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [v7.0.0] - 2026-12-10

### Fixed
- **Android Build Failure with Latest Flutter SDK**: Bumped Android Gradle Plugin from `9.1.0` to `9.3.1` (Flutter now requires AGP `>= 9.1.1` and warns below `9.3.1`), Kotlin Gradle Plugin from `2.4.0` to `2.4.20`, and the Gradle wrapper from `9.3.1` to `9.5.0`, restoring `flutter run` / `flutter build apk` on devices.
- **"Could not connect to Kotlin compile daemon"**: Added `kotlin.compiler.execution.strategy=in-process` to `android/gradle.properties` so Kotlin compiles inside the Gradle daemon instead of a separate, memory-starved Kotlin daemon.

### Changed
- **Repository Hygiene**: Stopped tracking generated / machine-specific files (`pubspec.lock`, `android/build/`, `macos/Flutter/GeneratedPluginRegistrant.swift`, `linux|windows/flutter/generated_plugin_registrant.*`, `generated_plugins.cmake`, and `windows/packages/` NuGet output) and added them to `.gitignore`.
- Bumped application version to `7.0.0+9` in `pubspec.yaml` and created the `version-7` release line branch.

---

## [v6.0.0] - 2026-12-10

### Added
- **Master Toggle for Card Wi-Fi Features (`enableCardWifiName`)**: Added `enableCardWifiName` (default `false`) to `SettingsModel`, `SettingsTab`, and `SettingsExcelCodec` to cleanly enable or disable all Wi-Fi card binding UI, filters, and mismatch checks on demand.
- **Active Connected Card State (`متصل الآن ●`) with Auto-Pinning & Transition**: Added `isCurrentlyConnected` (`@HiveField(10)`) to `CardModel` and atomic `HiveHelper.setActiveConnectedCard(int? cardId)`. Connecting with a card highlights it with a pulsing live beacon, glowing emerald border, and gradient surface pinned at the top of the list, automatically transitioning any previously connected card (or on logout) to normal "Used" (`مستخدم`) status.
- **Modern Collapsible Sliver Header & Premium Card UI/UX**: Refactored `HuntedCardsView` to `CustomScrollView` with a floating collapsible `SliverPersistentHeader` (hides smoothly when scrolling down, reappears immediately on scroll up) so the cards list enjoys maximum viewport height, paired with a redesigned 16px rounded card layout with colored status accent bars and smooth `AnimatedContainer` transitions.
- **Expanded Unit Test Coverage**: Added unit tests for `enableCardWifiName` default/serialization and `setActiveConnectedCard` pinning/switching/logout transitions (49 passing tests).

### Changed
- Bumped application version to `6.0.0+8` in `pubspec.yaml` and created the `version-6` release line branch.

---

## [v5.0.0] - 2026-12-09

### Fixed
- **Android 12+ Wi-Fi SSID Detection (`FLAG_INCLUDE_LOCATION_INFO`)**: Updated `MainActivity.registerNetworkCallback()` to use `ConnectivityManager.NetworkCallback.FLAG_INCLUDE_LOCATION_INFO` on Android 12+ (API 31+) and cache the unredacted SSID from `onCapabilitiesChanged`, plus automatic refresh in `onResume()` and `onRequestPermissionsResult()`.
- **Accurate Wi-Fi Connected vs. GPS/Permission Missing Diagnostics**: Added `getWifiConnectionInfo()` and `openLocationSettings()` in `MainActivity.java` and `WifiConnectionInfo` in `NativeBridge` so the app never falsely displays "Not connected to Wi-Fi" when Wi-Fi is connected but Android hides the SSID due to Location (GPS) being off or missing permission.
- **Signal-Sorted Nearby Wi-Fi Discovery & Persistent Known Networks**: Triggered `startScan()` and sorted `WifiManager.getScanResults()` by signal strength (`level` descending), automatically persisting discovered SSIDs into Hive's `known_wifi_ssids` history.
- **1-Tap GPS & Permission Actions in Cards Tab & Wi-Fi Picker**: Updated the Live Wi-Fi Bar (`HuntedCardsView`) and Wi-Fi assignment dialog (`CardsDialogs.showAssignWifiNetworkDialog`) with clear diagnostic banners, 1-tap "Enable GPS" / "Grant Permission" buttons, and an in-dialog refresh button.

### Changed
- Bumped application version to `5.0.0+7` in `pubspec.yaml` and created the `version-5` release line branch.

---

## [v4.0.0] - 2026-12-09

### Added
- **Per-Card Wi-Fi SSID Binding & Saved/Nearby Network Picker**: Added `wifiName` (`@HiveField(9)`) to `CardModel`, Hive storage, and optional column G in `CardsExcelCodec`, plus native `getSavedWifiNetworks()` across Android (Root `WifiConfigStore.xml`, legacy `getConfiguredNetworks`, and `getScanResults`) and Windows (`netsh wlan show profiles`). Added single-card and bulk Wi-Fi assignment dialog highlighting the currently connected Wi-Fi as default.
- **3-State Card Availability (`Available` / `Unavailable` / `Unchecked`)**: Upgraded `CardModel.isAvailable` to nullable `bool?` with a dedicated `غير مفحوص` filter chip and badge, preserving unchecked cards untouched on completion or manual stop.
- **Separated Auto-Notes & Portal Quota Snapshot**: Added dedicated `autoNotes` (`@HiveField(8)`) separated from user `notes`, with automatic migration of legacy system notes and `CardPortalSnapshot` extraction of remaining time (`var time2`) and remaining data (`var by` / `unlimited`) from `/status` and `/logout`.
- **Configurable Fast Logout & Post-Success Delay Skip**: Added 4 toggles in `SettingsModel`, `SettingsTab`, and `SettingsExcelCodec` (`fastAvailabilityLogout`, `skipDelayAfterSuccessInAvailability`, `fastHuntingLogout`, `skipDelayAfterSuccessInHunting`) with fast `/logout` + `deleteAllCookies()` polling and immediate advancement after successful availability checks.
- **Interactive Batch Availability Summary & Live Wi-Fi Bar**: Added network-mismatch skipping during availability checks, an interactive post-check summary dialog (`showAvailabilitySummaryDialog`) with filterable KPIs and copy/select/export actions, and a Live Wi-Fi Bar with "Current Wi-Fi Only" filtering in `HuntedCardsView`.
- **Network-Aware Auto-Login Safety**: `triggerAutoLoginIfNeeded` now aborts immediately if Wi-Fi is off/disconnected, skips cards belonging to different Wi-Fi networks, and stops without mutating card state on transient `networkError`.

### Fixed
- **Screen-Off WebView Deadlock & Unresponsive Stop Button**: Added `HunterForegroundService` (`PARTIAL_WAKE_LOCK` + `WifiLock`) during batch availability checks, strict 5s `.timeout()` and auto-recovery on all raw WebView JS calls in `FlutterHunterBrowserController`, and `_runGeneration` cancellation tokens + watchdog force-stop in `HunterEngine` and `CardsProvider`.
- **False-Positive "Connected" Status in Single-Card Login**: Replaced boolean `loginWithCard` with strict 3-way `PortalLoginResult` (`success` / `rejected` / `networkError`), removing loose `isSuccessBody` keywords (`welcome`, `مرحباً`, `logout`, `connected`), fixing non-status 302 redirects, auto-logging out active prior sessions, and keeping card state untouched on network errors.

### Changed
- Bumped application version to `4.0.0+6` in `pubspec.yaml` and created the `version-4` release line branch.

---

## [v3.0.0] - 2026-12-07

### Added
- **Full Hive Database JSON Backup & Restore**: Unified `HiveBackupCodec` and `HiveHelper.exportFullBackupMap` / `restoreFullBackupMap` supporting all 5 Hive boxes (`found_cards`, `tested_cards`, `settings`, `hunter_state`, `subscription`), with cross-platform native JSON file pickers (`MainActivity.pickJsonFile`, Windows PowerShell dialog, Web FileReader) and `SubscriptionService.reloadLocalSubscription()`.
- **Connection Speed Control & Portal Injection**: Added `enableConnectionSpeed`, `connectionSpeedValue`, and `speedField` to `SettingsModel`, injected automatically into both WebView JS (`applyConfiguredSpeed()`) and HTTP POST login flows, with quick speed preset chips in `SettingsTab`.
- **Excel Templates & Positional Card Import**: Added `CardsExcelCodec.encodeTemplateToExcelBytes` (with optional example row), positional column parsing with `skipFirstRow` toggle, shared `ExcelCellUtils`, and reusable `excel_dialogs.dart` with simulated table preview.
- **Android Debug/Release Isolation**: Configured `applicationIdSuffix = ".debug"` and `manifestPlaceholders["appName"]` (`Network Hunter Debug` vs. `Network Hunter`) so Debug and Release builds coexist on Android without wiping Release Hive data.
- **Expanded Test Coverage**: Added `test/hive_backup_codec_test.dart` and new unit/widget tests for positional Excel import, template generation, connection speed presets, and `CardsTab` filtering/selection workflows.

### Changed
- **Modular UI Architecture**: Refactored `CardsTab`, `SettingsTab`, and `DeveloperTab` into focused modular sub-views, sections, cards, and dialogs under `lib/presentation/screens/{cards,settings,developer}/`.
- **Portal Session Service Extraction**: Extracted captive portal login check and logout/session purge logic from `CardsProvider` into dedicated `PortalSessionService`.
- **Release & Branching**: Bumped application version to `3.0.0+5` in `pubspec.yaml` and added the `version-3` release line branch.

### Removed
- Removed unused `sqflite` and `sqflite_common_ffi` dependencies (and macOS `SqflitePlugin` registration) as well as unused `settings_model.g.dart` Hive TypeAdapter generation.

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

[v6.0.0]: https://github.com/eng-aymsif/network-hunter-flutter/compare/v5.0.0...v6.0.0
[v5.0.0]: https://github.com/eng-aymsif/network-hunter-flutter/compare/v4.0.0...v5.0.0
[v4.0.0]: https://github.com/eng-aymsif/network-hunter-flutter/compare/v3.0.0...v4.0.0
[v3.0.0]: https://github.com/eng-aymsif/network-hunter-flutter/compare/v2.1.0...v3.0.0
[v2.1.0]: https://github.com/eng-aymsif/network-hunter-flutter/compare/v2.0.0...v2.1.0
[v2.0.0]: https://github.com/eng-aymsif/network-hunter-flutter/compare/v1.1.0...v2.0.0
[v1.1.0]: https://github.com/eng-aymsif/network-hunter-flutter/compare/v1.0.0...v1.1.0
[v1.0.0]: https://github.com/eng-aymsif/network-hunter-flutter/releases/tag/v1.0.0
