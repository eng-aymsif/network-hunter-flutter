# Network Hunter Flutter

> Network Hunter Flutter is a multi-platform Flutter application (Android, Windows Desktop, and Web) for captive portal automation, smart auto-login queues, sequential card availability verification, Excel import/export, and Frappe-backed subscription management.
>
> تطبيق Network Hunter Flutter هو تطبيق متعدد المنصات (Android وWindows Desktop وWeb) لأتمتة بوابات الدخول (Captive Portals)، وطابور الدخول التلقائي الذكي، وفحص توفر البطاقات التتابعي، وتصدير/استيراد ملفات Excel، وإدارة الاشتراكات المرتبطة بنظام Frappe.

---

## Features / الميزات

### English

- **Multi-Platform Architecture** — Runs on Android, Windows Desktop (100% offline desktop build support), and Web with a responsive Master-Detail UI
- **Captive Portal Hunting Engine** — State-machine engine with dynamic JS injection, interruptible delays, strict WebView timeouts, and fail-safe stop watchdog
- **Sequential Card Availability Checker** — Verify availability of selected or individual saved cards with retry handling and clean session logout without mutating hunt state
- **Smart Auto-Login Queue** — Automatic login queue for hunted cards with drag-and-drop priority ordering and dual captive portal detection
- **Persistent Background Hunting (Android)** — Native `HunterForegroundService` with WakeLocks, live notification updates, custom alert sound/vibration controls, and task lifecycle handling
- **Excel Export & Import with Preview** — Export and import both cards (`status_logs_v2.xlsx` schema) and app settings across Android, Windows, and Web with pre-import validation previews
- **Fast NoSQL Local Storage** — Powered by Hive with TypeAdapters for hunted cards, tested cards, app settings, and offline subscription fallback
- **Frappe Subscription & Security** — Backend subscription verification, quota enforcement, device clock anti-tamper, and anti-downgrade / force-update protection

### العربية

- **معمارية متعددة المنصات** — يعمل على Android وWindows Desktop (مع دعم البناء الكامل دون إنترنت) وWeb بواجهة متجاوبة (Master-Detail)
- **محرك أتمتة بوابات الدخول** — محرك مبني على آلة حالات (State Machine) مع حقن JS ديناميكي، فترات انتظار قابلة للمقاطعة، ومهلات WebView صارمة مع حارس إيقاف آمن
- **فحص توفر البطاقات التتابعي** — التحقق من توفر البطاقات المختارة أو بطاقة منفردة مع إعادة المحاولة التلقائية وتسجيل الخروج النظيف دون التأثير على إحصاءات الصيد
- **طابور الدخول التلقائي الذكي** — طابور اتصال تلقائي للبطاقات المصطادة مع إعادة ترتيب الأولوية بالسحب والإفلات واكتشاف مزدوج لبوابات الدخول
- **الصيد الخلفي المستمر (Android)** — خدمة أصلية `HunterForegroundService` مع WakeLocks وإشعارات حية وأصوات واهتزازات تنبيه مخصصة وإدارة دورة حياة التطبيق
- **تصدير واستيراد Excel مع المعاينة** — تصدير واستيراد البطاقات (مطابق لقالب `status_logs_v2.xlsx`) والإعدادات عبر Android وWindows وWeb مع معاينة وتحقق قبل الاعتماد
- **تخزين محلي سريع بـ Hive** — قاعدة بيانات NoSQL محلية مع TypeAdapters للبطاقات المصطادة والمفحوصة والإعدادات ودعم العمل دون اتصال للاشتراكات
- **نظام الاشتراكات والأمان (Frappe)** — التحقق من الاشتراك عبر الخادم، ضبط الحصص، الحماية من التلاعب بساعة الجهاز، ومنع الرجوع لإصدارات أقدم

---

## Branching & Release Model / هيكل الفروع والإصدارات

| Branch / الفرع | Purpose / الغرض |
|---|---|
| `main` | Latest stable production release / أحدث إصدار مستقر |
| `develop` | Default local development branch / الفرع الافتراضي المحلي للتطوير |
| `version-1` | v1.x release line (Android + Hive + Frappe Subscription) / خط إصدارات الجيل الأول |
| `version-2` | v2.x release line (Multi-Platform + Availability Checker + Excel Import/Export) / خط إصدارات الجيل الثاني |

---

## Architecture / البنية المعمارية

```text
lib/
├── core/           # Theme, native bridge, platform env (IO/Web/Stub), Excel codecs, sound helper
├── data/           # Hive & SQLite datasources, Hive TypeAdapter models (Card, Settings, Subscription)
├── domain/         # HunterEngine state machine, platform adapters, interfaces, unban & formatter services
└── presentation/   # ChangeNotifier providers (Engine, Cards, Settings, Subscription) & responsive screens
```

---

## Getting Started / التثبيت والتشغيل

### Prerequisites / المتطلبات

- Flutter SDK (stable, Dart `>=3.13.5`)
- Android Studio / Android SDK (for Android builds)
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
