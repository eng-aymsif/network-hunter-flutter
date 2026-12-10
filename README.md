# Network Hunter Flutter

> Network Hunter Flutter is a multi-platform Flutter application (Android, Windows Desktop, and Web) for captive portal automation, smart auto-login queues, sequential card availability verification, Excel import/export, and Frappe-backed subscription management.
>
> تطبيق Network Hunter Flutter هو تطبيق متعدد المنصات (Android وWindows Desktop وWeb) لأتمتة بوابات الدخول (Captive Portals)، وطابور الدخول التلقائي الذكي، وفحص توفر البطاقات التتابعي، وتصدير/استيراد ملفات Excel، وإدارة الاشتراكات المرتبطة بنظام Frappe.

---

## Features / الميزات

### English

- **Multi-Platform Architecture** — Runs on Android, Windows Desktop (100% offline desktop build support), and Web with a responsive Master-Detail UI
- **Captive Portal Hunting Engine** — State-machine engine with dynamic JS injection, interruptible delays, strict WebView timeouts, and fail-safe stop watchdog
- **Sequential Card Availability Checker & Interactive Summary** — 3-state card availability (`Available`, `Unavailable`, `Unchecked`), Wi-Fi SSID mismatch skipping, automatic portal remaining time/data extraction, configurable fast `/logout` & post-success delay skip, `HunterForegroundService` background protection, and an interactive post-check summary dialog with copy/select/export actions
- **Per-Card Wi-Fi Binding & Network-Aware Auto-Login** — Bind cards to Wi-Fi SSIDs via a saved/nearby/current network picker, filter by current Wi-Fi via the Live Wi-Fi Bar, enforce strict 3-way real login verification (`success` / `rejected` / `networkError`), and automatically skip mismatched cards or abort auto-login when Wi-Fi is off
- **Separated Auto-Notes vs. User Notes** — Dedicated `autoNotes` field for portal status & remaining time/data snapshots, keeping user `notes` completely untouched by automated operations
- **Persistent Background Hunting (Android)** — Native `HunterForegroundService` with WakeLocks, live notification updates, custom alert sound/vibration controls, and task lifecycle handling
- **Excel Export, Template Generation & Positional Import** — Export and import both cards (`status_logs_v2.xlsx` schema) and app settings across Android, Windows, and Web with downloadable `.xlsx` templates, positional column parsing, and pre-import validation previews
- **Full Hive JSON Backup & Restore** — Export and restore all 5 Hive boxes (`found_cards`, `tested_cards`, `settings`, `hunter_state`, `subscription`) as a unified JSON archive across Android, Windows, and Web
- **Connection Speed Control** — Optional portal speed selection (`speed` / `domain` field) with quick speed presets injected into both WebView JS and HTTP login flows
- **Fast NoSQL Local Storage** — Powered exclusively by Hive with clean modular services (`PortalSessionService`) and offline subscription fallback
- **Frappe Subscription & Security** — Backend subscription verification, quota enforcement, device clock anti-tamper, and anti-downgrade / force-update protection

### العربية

- **معمارية متعددة المنصات** — يعمل على Android وWindows Desktop (مع دعم البناء الكامل دون إنترنت) وWeb بواجهة متجاوبة (Master-Detail)
- **محرك أتمتة بوابات الدخول** — محرك مبني على آلة حالات (State Machine) مع حقن JS ديناميكي، فترات انتظار قابلة للمقاطعة، ومهلات WebView صارمة مع حارس إيقاف آمن
- **فحص توفر البطاقات التتابعي والملخص التفاعلي** — حالة توافر ثلاثية (متاح / غير متاح / غير مفحوص)، تخطي الكروت ذات الشبكة المختلفة، استخراج الوقت والتحميل المتبقي تلقائياً، خيارات تسريع الخروج عبر `/logout` وإلغاء انتظار الـ 10 ثوانٍ بعد النجاح، حماية الخلفية بـ `HunterForegroundService`، وديالوج ملخص تفاعلي بالنتائج وإجراءات سريعة
- **ربط الكروت بشبكة الواي فاي والاتصال التلقائي الذكي** — تعيين اسم شبكة الواي فاي لكل كرت أو دفعة كروت عبر قائمة الشبكات المحفوظة والقريبة مع تمييز الشبكة المتصلة حالياً، شريط الشبكة الحي وفلتر «الحالية فقط»، تحقق فعلي صارم ثلاثي النتائج عند الاتصال بالكرت، وتجاوز الكروت المختلفة أو إيقاف الاتصال التلقائي فوراً عند إغلاق الواي فاي
- **فصل الملاحظات التلقائية عن ملاحظات المستخدم** — حقل مستقل `autoNotes` لحفظ الوقت والتحميل المتبقي وحالة الاتصال/الخروج دون المساس بملاحظات المستخدم الخاصة
- **الصيد الخلفي المستمر (Android)** — خدمة أصلية `HunterForegroundService` مع WakeLocks وإشعارات حية وأصوات واهتزازات تنبيه مخصصة وإدارة دورة حياة التطبيق
- **تصدير واستيراد Excel وتوليد القوالب** — تصدير واستيراد البطاقات (مطابق لقالب `status_logs_v2.xlsx`) والإعدادات عبر Android وWindows وWeb مع توليد قوالب `.xlsx` جاهزة، والقراءة حسب ترتيب الأعمدة، ومعاينة وتحقق قبل الاعتماد
- **النسخ الاحتياطي والاستعادة الكاملة لـ Hive (JSON)** — تصدير واستعادة جميع صناديق Hive الخمسة في ملف JSON موحّد عبر Android وWindows وWeb
- **التحكم بسرعة الاتصال** — إعداد اختياري لتحديد سرعة الاستخدام مع قوالب سرعة جاهزة يتم حقنها تلقائياً في WebView وطلبات HTTP
- **تخزين محلي سريع بـ Hive** — قاعدة بيانات NoSQL محلية خالصة مع معمارية معيارية (`PortalSessionService` وشاشات مجزأة) ودعم العمل دون اتصال للاشتراكات
- **نظام الاشتراكات والأمان (Frappe)** — التحقق من الاشتراك عبر الخادم، ضبط الحصص، الحماية من التلاعب بساعة الجهاز، ومنع الرجوع لإصدارات أقدم

---

## Branching & Release Model / هيكل الفروع والإصدارات

| Branch / الفرع | Purpose / الغرض |
|---|---|
| `main` | Latest stable production release / أحدث إصدار مستقر |
| `develop` | Default local development branch / الفرع الافتراضي المحلي للتطوير |
| `version-1` | v1.x release line (Android + Hive + Frappe Subscription) / خط إصدارات الجيل الأول |
| `version-2` | v2.x release line (Multi-Platform + Availability Checker + Excel Import/Export) / خط إصدارات الجيل الثاني |
| `version-3` | v3.x release line (Full Hive JSON Backup/Restore + Connection Speed + Excel Templates + Modular UI) / خط إصدارات الجيل الثالث |
| `version-4` | v4.x release line (3-State Availability + Separated Auto-Notes + Fast Logout + Wi-Fi Card Binding + Real 3-Way Login Verification) / خط إصدارات الجيل الرابع |
| `version-5` | v5.x release line (Android 12+ Unredacted Wi-Fi SSID `FLAG_INCLUDE_LOCATION_INFO` + GPS/Permission Diagnostics + Signal-Sorted Nearby Wi-Fi Discovery) / خط إصدارات الجيل الخامس |
| `version-6` | v6.x release line (Configurable Wi-Fi Card Binding Toggle + Active Connected Card State with Pulsing Highlight & Auto-Pinning + Collapsible Sliver Header & Premium Card UI) / خط إصدارات الجيل السادس |
| `version-7` | v7.x release line (Android Toolchain Upgrade: AGP 9.3.1 + Kotlin 2.4.20 + Gradle 9.5.0 + In-Process Kotlin Compilation + Untracked Generated Files) / خط إصدارات الجيل السابع |

---

## Architecture / البنية المعمارية

```text
lib/
├── core/           # Theme, native bridge, platform env (IO/Web/Stub), Excel & Hive JSON codecs, PortalSessionService, sound helper
├── data/           # Hive datasources & models (Card, TestedCard, Settings, Subscription)
├── domain/         # HunterEngine state machine, platform adapters, interfaces, unban & formatter services
└── presentation/   # ChangeNotifier providers & modular responsive screens (cards/, settings/, developer/, widgets/)
```

---

## Getting Started / التثبيت والتشغيل

### Prerequisites / المتطلبات

- Flutter SDK (stable, Dart `>=3.13.5`)
- Android Studio / Android SDK (for Android builds) — Android toolchain: AGP `9.3.1`, Kotlin `2.4.20`, Gradle wrapper `9.5.0` (downloaded automatically)
- Visual Studio C++ Desktop workload (for Windows builds — or use `install_and_build_windows.bat`)

### Setup & Run / الإعداد والتشغيل

```bash
git clone -b develop https://github.com/eng-aymsif/network-hunter-flutter.git
cd network-hunter-flutter
flutter pub get
flutter run
```

### Verification / الفحص والاختبارات

```bash
flutter analyze
flutter test
```

### Android Debug vs. Release & Data Preservation / فصل نسخ أندرويد (Debug و Release) والحفاظ على البيانات

> [!IMPORTANT]
> **الحفاظ على بيانات نسخة Release المثبتة على الهاتف عند التطوير:**
> - تستخدم نسخة التطوير (Debug) معرّفاً مستقلاً (`com.example.networking.debug`) واسماً مميزاً (**Network Hunter Debug**) بفضل `applicationIdSuffix = ".debug"` في `android/app/build.gradle.kts`.
> - عند تشغيل المشروع من Android Studio بوضع Debug، يتم تثبيت **Network Hunter Debug** كتطبيق ثانٍ منفصل بجانب نسخة **Network Hunter** (Release) دون إلغاء تثبيتها أو مسح قاعدة بيانات Hive الخاصة بها.
> - لتحديث نسخة Release المثبتة مسبقاً على هاتفك (وإضافة ميزة النسخ الاحتياطي الكامل بصيغة JSON فيها) **دون فقدان بياناتك الحالية**، قم ببناء نسخة Release جديدة عبر الأمر:
>   ```bash
>   flutter build apk --split-per-abi
>   ```
>   ثم ثبّت ملف الـ APK المناسب لمعالج هاتفك مباشرة فوق النسخة المثبتة حالياً (سيتم التحديث فوقها بنفس المعرّف والتوقيع مع الاحتفاظ بجميع البيانات).
> - يمكنك بعد ذلك استخدام قسم **النسخ الاحتياطي واستعادة قاعدة البيانات الكاملة (Hive)** داخل تبويب الإعدادات لتصدير جميع الصناديق الخمسة إلى ملف JSON ونقلها بين نسخة Release ونسخة Debug في أي وقت.
>
> **Preserving Installed Release Data During Development:**
> - Debug builds use an isolated application ID (`com.example.networking.debug`) and launcher label (**Network Hunter Debug**) via `applicationIdSuffix = ".debug"`, allowing Debug and Release (`com.example.networking`) to coexist side by side without uninstalling or wiping Release Hive data.
> - To upgrade an existing Release installation in place without losing data, build a new Release APK with `flutter build apk --split-per-abi` and install it directly over the existing Release app. You can then use the **Full Hive Database Backup & Restore (JSON)** section in Settings to transfer data between Release and Debug builds at any time.

---

## Releases & Changelog / الإصدارات وسجل التغييرات

See [CHANGELOG.md](CHANGELOG.md) and the [GitHub Releases](https://github.com/eng-aymsif/network-hunter-flutter/releases) page for detailed bilingual release notes.

راجع ملف [CHANGELOG.md](CHANGELOG.md) وصفحة [إصدارات GitHub](https://github.com/eng-aymsif/network-hunter-flutter/releases) للاطلاع على ملاحظات الإصدارات المفصّلة باللغتين.

---

## License / الترخيص

Private / Proprietary — All rights reserved.

---

## Contact / التواصل

- **Project / المشروع:** Network Hunter Flutter
- **Description / الوصف:** Multi-platform captive portal automation, card availability checker, and smart auto-login application (Android, Windows, Web).
- **Developer / المطور:** Ayman Mohammed Saif Al-Maqtari — أيمن محمد سيف المقطري
- **Facebook / فيسبوك:** [أيمن محمد سيف المقطري][facebook]
- **WhatsApp / واتساب:** [‎+967 777 609 160‎][whatsapp]

[facebook]: https://www.facebook.com/aymansifq/
[whatsapp]: https://wa.me/967777609160
