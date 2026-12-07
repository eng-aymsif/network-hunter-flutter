import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:networking/data/datasources/hive_helper.dart';
import 'package:networking/data/models/card_model.dart';
import 'package:networking/data/models/settings_model.dart';
import 'package:networking/domain/engine/hunter_engine.dart';
import 'package:networking/main.dart';
import 'package:networking/presentation/providers/cards_provider.dart';
import 'package:networking/presentation/providers/engine_provider.dart';
import 'package:networking/presentation/providers/logs_provider.dart';
import 'package:networking/presentation/providers/settings_provider.dart';
import 'package:networking/presentation/screens/cards_tab.dart';
import 'package:networking/presentation/screens/home_screen.dart';
import 'package:networking/presentation/screens/settings_tab.dart';
import 'package:networking/presentation/widgets/engine_status_badge.dart';
import 'package:networking/presentation/widgets/stat_card.dart';
import 'package:networking/core/constants/app_colors.dart';

void _dummyToggle() {}

void main() {
  setUpAll(() async {
    final temp = Directory.systemTemp.createTempSync('widget_test_hive_');
    await HiveHelper.instance.init(temp.path);
  });

  testWidgets('App basic smoke test', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const NetworkHunterApp(
      home: HomeScreen(onToggleTheme: _dummyToggle, isDark: false),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(NetworkHunterApp), findsOneWidget);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Status badge wraps long messages on a narrow screen', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        builder: _LargeTextBuilder.build,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: const EngineStatusBadge(
                status: EngineStatus.error,
                statusText:
                    'توقفت العملية بسبب خطأ اتصال طويل جداً أثناء التحقق من صفحة الدخول '
                    'ERR_INTERNET_DISCONNECTED، يرجى التحقق من اتصال الشبكة ثم إعادة المحاولة.',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EngineStatusBadge), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Statistics card fits a narrow cell with enlarged text', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        builder: _LargeTextBuilder.build,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 150,
              height: 104,
              child: const StatCard(
                title: 'إجمالي المحاولات',
                value: '12345',
                valueColor: AppColors.primary,
                icon: Icons.sync,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('tab transitions preserve unsaved settings', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const NetworkHunterApp(
      home: HomeScreen(onToggleTheme: _dummyToggle, isDark: false),
    ));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('الإعدادات'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('إعدادات الشبكة ومسارات صفحة الدخول'), findsOneWidget);

    final urlField = find.byWidgetPredicate((w) => w is TextFormField && w.controller != null).first;
    await tester.enterText(urlField, 'https://network.local');

    await tester.tap(find.text('التحكم'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('الإعدادات'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final settingsField = tester.widget<TextFormField>(urlField);
    expect(settingsField.controller!.text, 'https://network.local');

    await tester.tap(find.text('الكروت'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('السجلات'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('CardsTab filters, selection-only export, and Excel import dialog', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final helper = HiveHelper.instance;
    final cardsProv = CardsProvider();
    final settingsProv = SettingsProvider();
    final engineProv = EngineProvider();
    final logsProv = LogsProvider();
    await tester.runAsync(() async {
      await helper.clearAllCards();
      await helper.saveSettings(
        SettingsModel(enableExcelImportExport: true),
      );
      await helper.importCardsBatch([
        CardModel(
          cardNumber: '1001001',
          loginUrl: 'http://a.com',
          foundAt: '2026-12-07 10:00:00',
          isUsed: false,
          isAvailable: true,
        ),
        CardModel(
          cardNumber: '1001002',
          loginUrl: 'http://a.com',
          foundAt: '2026-12-07 10:05:00',
          isUsed: false,
          isAvailable: false,
        ),
      ]);
      await cardsProv.loadCards();
      await settingsProv.loadSettings();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: cardsProv),
          ChangeNotifierProvider.value(value: settingsProv),
          ChangeNotifierProvider.value(value: engineProv),
          ChangeNotifierProvider.value(value: logsProv),
        ],
        child: const MaterialApp(
          home: Scaffold(body: CardsTab()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 1. Both cards visible initially, Export button hidden when nothing selected
    expect(find.text('1001001'), findsOneWidget);
    expect(find.text('1001002'), findsOneWidget);
    expect(find.text('تصدير Excel'), findsNothing);

    // 2. Tap 'غير متاح' filter chip => only unavailable card 1001002 remains
    await tester.tap(find.text('غير متاح').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('1001001'), findsNothing);
    expect(find.text('1001002'), findsOneWidget);

    // 3. Long press card => enters selection mode and reveals Export Excel button
    await tester.longPress(find.text('1001002'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('تم تحديد (1) كرت'), findsOneWidget);
    expect(find.text('تصدير Excel'), findsOneWidget);

    // 4. Clear selection => Export button disappears again
    await tester.tap(find.byTooltip('إلغاء التحديد'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('تصدير Excel'), findsNothing);

    // 5. Tap Import Excel icon => shows Import Dialog with simulated table & template button
    await tester.tap(find.byTooltip('استيراد كروت من ملف Excel (.xlsx)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('استيراد كروت من ملف Excel'), findsOneWidget);
    expect(find.text('A • رقم الكرت *'), findsOneWidget);
    expect(find.text('تنزيل / حفظ قالب ملف Excel (.xlsx)'), findsOneWidget);
    expect(
      find.text('إضافة صف بيانات تجريبي (Example) داخل القالب'),
      findsOneWidget,
    );

    await tester.runAsync(() => helper.clearAllCards());
    await tester.pumpWidget(const SizedBox.shrink());
    engineProv.dispose();
    cardsProv.dispose();
    settingsProv.dispose();
    logsProv.dispose();
  });

  testWidgets('SettingsTab connection speed toggle and quick preset chips', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final settingsProv = SettingsProvider();
    addTearDown(() => settingsProv.dispose());
    await tester.runAsync(() async {
      await HiveHelper.instance.saveSettings(SettingsModel());
      await settingsProv.loadSettings();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settingsProv,
        child: const MaterialApp(
          home: Scaffold(body: SettingsTab()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final speedToggle = find.text('تفعيل تحديد سرعة الاستخدام عند الاتصال');
    await tester.scrollUntilVisible(
      speedToggle,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();

    // Initially disabled => presets not shown
    expect(find.text('سرعة عالية (512k/2048k)'), findsNothing);

    // Enable speed setting
    await tester.tap(speedToggle);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Presets now visible; tap high speed preset
    final highPreset = find.text('سرعة عالية (512k/2048k)');
    await tester.scrollUntilVisible(
      highPreset,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(highPreset);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(settingsProv.settings.enableConnectionSpeed, isTrue);
    expect(settingsProv.settings.connectionSpeedValue, '512k/2048k');
  });
}

class _LargeTextBuilder {
  static Widget build(BuildContext context, Widget? child) {
    return MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: const TextScaler.linear(1.25)),
      child: child!,
    );
  }
}
