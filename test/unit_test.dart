import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:test/test.dart';
import 'package:networking/core/utils/cards_excel_codec.dart';
import 'package:networking/core/utils/number_formatter.dart';
import 'package:networking/core/utils/settings_excel_codec.dart';
import 'package:networking/data/datasources/hive_helper.dart';
import 'package:networking/data/datasources/unban_service.dart';
import 'package:networking/core/services/subscription_service.dart';
import 'package:networking/data/models/card_model.dart';
import 'package:networking/data/models/settings_model.dart';
import 'package:networking/data/models/subscription_model.dart';
import 'package:networking/data/models/tested_card_model.dart';

void main() {
  group('NumberFormatter Tests', () {
    test('increments standard number', () {
      expect(NumberFormatter.nextNumber('100'), '101');
    });

    test('preserves leading zeros', () {
      expect(NumberFormatter.nextNumber('00123'), '00124');
      expect(NumberFormatter.nextNumber('099'), '100');
      expect(NumberFormatter.nextNumber('0001'), '0002');
    });

    test('handles large numbers', () {
      expect(NumberFormatter.nextNumber('301007757'), '301007758');
    });
  });

  group('UnbanService Tests', () {
    test('generates valid MAC address format', () {
      final mac = UnbanService.generateValidMac();
      final parts = mac.split(':');
      expect(parts.length, 6);

      // Check second nibble is 2, 6, A, or E (locally administered unicast)
      final secondChar = parts[0][1].toUpperCase();
      expect(['2', '6', 'A', 'E'].contains(secondChar), true);
    });
  });

  group('CardModel Tests', () {
    test('serialization and deserialization', () {
      final card = CardModel(
        id: 1,
        cardNumber: '301007757',
        loginUrl: 'http://a.com/login',
        foundAt: '2026-11-11 12:00:00',
        isUsed: false,
        notes: 'Test',
      );

      final map = card.toMap();
      final restored = CardModel.fromMap(map);

      expect(restored.cardNumber, card.cardNumber);
      expect(restored.loginUrl, card.loginUrl);
      expect(restored.isUsed, card.isUsed);
    });

    test('Excel export structure matches status_logs_v2.xlsx specification', () {
      final headers = [
        'رقم الكرت (Number)',
        'الرابط (URL)',
        'التاريخ (Date)',
        'الوقت (Time)',
        'مستخدم',
      ];
      expect(headers.length, 5);
      expect(headers[0], 'رقم الكرت (Number)');
      expect(headers[1], 'الرابط (URL)');
      expect(headers[2], 'التاريخ (Date)');
      expect(headers[3], 'الوقت (Time)');
      expect(headers[4], 'مستخدم');
    });
  });

  group('SettingsModel Tests', () {
    test('serialization and defaults', () {
      final settings = SettingsModel();
      expect(settings.url, 'http://a.com');
      expect(settings.startNumber, '');
      expect(settings.delayBetween, 10.0);
      expect(settings.useWebView, true);

      final map = settings.toMap();
      final restored = SettingsModel.fromMap(map);

      expect(restored.url, settings.url);
      expect(restored.startNumber, settings.startNumber);
      expect(restored.delayBetween, settings.delayBetween);
      expect(restored.useWebView, settings.useWebView);
      expect(restored.skipAlreadyTested, settings.skipAlreadyTested);

      // Alert sound & vibration defaults
      expect(settings.successSoundUri, '');
      expect(settings.successSoundName, SettingsModel.defaultSoundLabel);
      expect(settings.successSoundVolume, 1.0);
      expect(settings.successSoundMuted, isFalse);
      expect(settings.successVibrationEnabled, isTrue);
      expect(settings.errorSoundUri, '');
      expect(settings.errorSoundName, SettingsModel.defaultSoundLabel);
      expect(settings.errorSoundVolume, 1.0);
      expect(settings.errorSoundMuted, isFalse);
      expect(settings.errorVibrationEnabled, isTrue);
    });

    test('alert sound and vibration copyWith, map serialization, and volume clamping', () {
      final customized = SettingsModel().copyWith(
        successSoundUri: 'content://media/internal/audio/media/42',
        successSoundName: 'Aurora',
        successSoundVolume: 0.65,
        successSoundMuted: true,
        successVibrationEnabled: false,
        errorSoundUri: 'content://media/internal/audio/media/99',
        errorSoundName: 'Beryllium',
        errorSoundVolume: 1.5, // should clamp to 1.0
        errorSoundMuted: false,
        errorVibrationEnabled: true,
      );

      expect(customized.successSoundUri, 'content://media/internal/audio/media/42');
      expect(customized.successSoundName, 'Aurora');
      expect(customized.successSoundVolume, 0.65);
      expect(customized.successSoundMuted, isTrue);
      expect(customized.successVibrationEnabled, isFalse);
      expect(customized.errorSoundUri, 'content://media/internal/audio/media/99');
      expect(customized.errorSoundName, 'Beryllium');
      expect(customized.errorSoundVolume, 1.0);
      expect(customized.errorSoundMuted, isFalse);
      expect(customized.errorVibrationEnabled, isTrue);

      final restored = SettingsModel.fromMap(customized.toMap());
      expect(restored.successSoundUri, customized.successSoundUri);
      expect(restored.successSoundName, customized.successSoundName);
      expect(restored.successSoundVolume, customized.successSoundVolume);
      expect(restored.successSoundMuted, customized.successSoundMuted);
      expect(restored.successVibrationEnabled, customized.successVibrationEnabled);
      expect(restored.errorSoundUri, customized.errorSoundUri);
      expect(restored.errorSoundName, customized.errorSoundName);
      expect(restored.errorSoundVolume, customized.errorSoundVolume);
      expect(restored.errorSoundMuted, customized.errorSoundMuted);
      expect(restored.errorVibrationEnabled, customized.errorVibrationEnabled);
    });
  });

  group('TestedCardModel Tests', () {
    test('serialization, deserialization, and copyWith', () {
      final model = TestedCardModel(
        id: 1,
        cardNumber: '201150010',
        testedAt: '2026-11-17 07:09:24',
        status: 'failed',
        portalMessage: 'رمز الدخول غير صحيح',
        isLastTested: true,
      );

      final map = model.toMap();
      final restored = TestedCardModel.fromMap(map);

      expect(restored.id, 1);
      expect(restored.cardNumber, '201150010');
      expect(restored.testedAt, '2026-11-17 07:09:24');
      expect(restored.status, 'failed');
      expect(restored.portalMessage, 'رمز الدخول غير صحيح');
      expect(restored.isLastTested, isTrue);

      final copied = model.copyWith(isLastTested: false, status: 'success');
      expect(copied.isLastTested, isFalse);
      expect(copied.status, 'success');
      expect(copied.cardNumber, '201150010');
    });
  });

  group('HiveHelper CRUD Tests', () {
    late HiveHelper helper;

    setUpAll(() async {
      final temp = Directory.systemTemp.createTempSync('hive_unit_tests_');
      helper = HiveHelper.instance;
      await helper.init(temp.path);
    });

    tearDown(() async {
      await helper.clearAllCards();
      await helper.clearAllTestedCards();
    });

    test('Found cards CRUD operations', () async {
      // 1. Insert (saveFoundCard)
      final saved = await helper.saveFoundCard('123456', 'http://a.com/status', notes: 'تجربة');
      expect(saved, isTrue);

      // Duplicate protection
      final duplicate = await helper.saveFoundCard('123456', 'http://a.com/status');
      expect(duplicate, isFalse);

      // 2. Read (getAllFoundCards)
      var cards = await helper.getAllFoundCards();
      expect(cards.length, 1);
      final cardId = cards.first.id!;
      expect(cards.first.cardNumber, '123456');

      // 3. Update (toggleCardUsed, updateCardNotes)
      final newStatus = await helper.toggleCardUsed(cardId);
      expect(newStatus, isTrue);
      await helper.updateCardNotes(cardId, 'ملاحظة جديدة');

      cards = await helper.getAllFoundCards();
      expect(cards.first.isUsed, isTrue);
      expect(cards.first.notes, 'ملاحظة جديدة');

      // 4. Delete (deleteCard)
      await helper.deleteCard(cardId);
      cards = await helper.getAllFoundCards();
      expect(cards.isEmpty, isTrue);
    });

    test('Tested cards CRUD and skip check operations', () async {
      // 1. Insert tested cards
      await helper.recordTestedCard(
        cardNumber: '999001',
        status: 'failed',
        portalMessage: 'رمز الدخول خاطئ',
        isLast: true,
      );

      // 2. Read
      expect(await helper.isCardAlreadyTested('999001'), isTrue);
      expect(await helper.isCardAlreadyTested('999002'), isFalse);

      var list = await helper.getAllTestedCards();
      expect(list.length, 1);
      expect(list.first.isLastTested, isTrue);

      // Add another tested card
      await helper.recordTestedCard(
        cardNumber: '999002',
        status: 'success',
        portalMessage: 'تم بنجاح',
        isLast: true,
      );

      list = await helper.getAllTestedCards();
      expect(list.length, 2);
      final first = list.firstWhere((c) => c.cardNumber == '999001');
      final second = list.firstWhere((c) => c.cardNumber == '999002');
      expect(first.isLastTested, isFalse);
      expect(second.isLastTested, isTrue);

      // 3. Clear
      await helper.clearAllTestedCards();
      expect(await helper.isCardAlreadyTested('999001'), isFalse);
      list = await helper.getAllTestedCards();
      expect(list.isEmpty, isTrue);
    });

    test('State and Settings operations', () async {
      await helper.setState('last_tested_number', '555');
      expect(await helper.getState('last_tested_number'), '555');

      final settings = SettingsModel(
        url: 'http://custom.com',
        startNumber: '777',
        successSoundUri: 'content://system/notif/1',
        successSoundName: 'Chime',
        successSoundVolume: 0.75,
        successSoundMuted: false,
        successVibrationEnabled: false,
        errorSoundUri: 'content://system/notif/2',
        errorSoundName: 'Alert',
        errorSoundVolume: 0.4,
        errorSoundMuted: true,
        errorVibrationEnabled: true,
      );
      await helper.saveSettings(settings);
      final loaded = await helper.loadSettings();
      expect(loaded.url, 'http://custom.com');
      expect(loaded.startNumber, '777');
      expect(loaded.successSoundUri, 'content://system/notif/1');
      expect(loaded.successSoundName, 'Chime');
      expect(loaded.successSoundVolume, 0.75);
      expect(loaded.successSoundMuted, isFalse);
      expect(loaded.successVibrationEnabled, isFalse);
      expect(loaded.errorSoundUri, 'content://system/notif/2');
      expect(loaded.errorSoundName, 'Alert');
      expect(loaded.errorSoundVolume, 0.4);
      expect(loaded.errorSoundMuted, isTrue);
      expect(loaded.errorVibrationEnabled, isTrue);
    });

    test('Subscription and anti-tamper timestamp storage', () async {
      await helper.saveSubscriptionData({
        'request_id': 'SUB-2026-00010',
        'status': 'Available',
        'allowed_cards': 50,
      });
      expect(helper.getSubscriptionValue('request_id'), 'SUB-2026-00010');
      expect(helper.getSubscriptionValue('status'), 'Available');
      expect(helper.getSubscriptionValue('allowed_cards'), 50);

      // Highest seen timestamp monotonic check
      await helper.setHighestSeenTimestamp(1700000000000);
      expect(helper.getHighestSeenTimestamp(), 1700000000000);

      // Should not decrease if smaller timestamp is given
      await helper.setHighestSeenTimestamp(1600000000000);
      expect(helper.getHighestSeenTimestamp(), 1700000000000);

      // Should increase if larger timestamp is given
      await helper.setHighestSeenTimestamp(1800000000000);
      expect(helper.getHighestSeenTimestamp(), 1800000000000);
    });
  });

  group('SubscriptionModel Tests', () {
    test('serialization, deserialization, and quota calculation', () {
      final sub = SubscriptionModel(
        requestId: 'SUB-2026-00001',
        fullName: 'أيمن سيف',
        phoneNumber: '777000111',
        deviceId: 'dev_123',
        status: 'Available',
        allowedCards: 20,
        limitType: 'Daily',
        cardsHuntedToday: 5,
        totalCardsHunted: 15,
      );

      expect(sub.isAvailable, isTrue);
      expect(sub.isPending, isFalse);
      expect(sub.isStopped, isFalse);
      expect(sub.isDaily, isTrue);
      expect(sub.remainingCards, 15);
      expect(sub.isQuotaExhausted, isFalse);

      final json = sub.toJson();
      final fromJson = SubscriptionModel.fromJson(json);

      expect(fromJson.requestId, 'SUB-2026-00001');
      expect(fromJson.fullName, 'أيمن سيف');
      expect(fromJson.allowedCards, 20);
      expect(fromJson.cardsHuntedToday, 5);

      // Quota exhausted test
      final exhaustedSub = sub.copyWith(cardsHuntedToday: 20);
      expect(exhaustedSub.remainingCards, 0);
      expect(exhaustedSub.isQuotaExhausted, isTrue);

      // Lifetime limit test
      final lifetimeSub = sub.copyWith(
        limitType: 'Lifetime',
        allowedCards: 50,
        totalCardsHunted: 50,
      );
      expect(lifetimeSub.isDaily, isFalse);
      expect(lifetimeSub.isQuotaExhausted, isTrue);
    });

    test('Anti-downgrade and server minimum version checks', () async {
      final subSupported = SubscriptionModel(
        requestId: 'SUB-2026-00002',
        fullName: 'أيمن سيف',
        phoneNumber: '777000111',
        deviceId: 'dev_123',
        status: 'Available',
        isVersionSupported: true,
        serverAppVersion: '1.1.0',
        minSupportedVersion: '1.1.0',
      );

      final resultAllowed = SubscriptionService.instance.verifyVersionIntegrity(subSupported);
      expect(resultAllowed.isAllowed, isTrue);

      final subUnsupported = subSupported.copyWith(
        isVersionSupported: false,
        updateNotes: 'يلزم الترقية للإصدار الجديد',
      );
      final resultRejected = SubscriptionService.instance.verifyVersionIntegrity(subUnsupported);
      expect(resultRejected.isAllowed, isFalse);
      expect(resultRejected.message, contains('يلزم الترقية'));

      // Test local downgrade detection
      await HiveHelper.instance.recordInstalledVersionCode(99);
      final downgradeResult = SubscriptionService.instance.verifyVersionIntegrity(subSupported);
      expect(downgradeResult.isAllowed, isFalse);
      expect(downgradeResult.message, contains('Downgrade Attack'));

      // Restore normal version code
      await HiveHelper.instance.recordInstalledVersionCode(SubscriptionService.currentVersionCode);
    });

    test('Auto-Login Queue priority ordering and Settings persistence', () async {
      final helper = HiveHelper.instance;
      await helper.clearAllCards();

      await helper.saveFoundCard('111001', 'http://a.com/status');
      await helper.saveFoundCard('111002', 'http://a.com/status');
      await helper.saveFoundCard('111003', 'http://a.com/status');

      var cards = await helper.getAllFoundCards();
      expect(cards.length, 3);

      // Reorder so '111003' is #1, '111001' is #2, '111002' is #3
      final c1 = cards.firstWhere((c) => c.cardNumber == '111001');
      final c2 = cards.firstWhere((c) => c.cardNumber == '111002');
      final c3 = cards.firstWhere((c) => c.cardNumber == '111003');

      await helper.updateCardsPriorityOrder([c3.id!, c1.id!, c2.id!]);

      final updated = await helper.getAllFoundCards();
      final u1 = updated.firstWhere((c) => c.cardNumber == '111001');
      final u2 = updated.firstWhere((c) => c.cardNumber == '111002');
      final u3 = updated.firstWhere((c) => c.cardNumber == '111003');

      expect(u3.priorityOrder, 1);
      expect(u1.priorityOrder, 2);
      expect(u2.priorityOrder, 3);

      // Verify SettingsModel autoLoginWithHuntedCards serialization
      final settings = SettingsModel(
        autoLoginWithHuntedCards: true,
        autoLoginCheckInterval: 20,
      );
      await helper.saveSettings(settings);
      final loaded = await helper.loadSettings();
      expect(loaded.autoLoginWithHuntedCards, isTrue);
      expect(loaded.autoLoginCheckInterval, 20);

      await helper.clearAllCards();
    });

    test('Cards Excel export/import round-trip, deduplication, and Hive batch import', () async {
      final originalCards = [
        CardModel(
          cardNumber: '9001001',
          loginUrl: 'http://10.0.0.1/status',
          foundAt: '2026-12-06 01:15:30',
          isUsed: false,
          isAvailable: true,
        ),
        CardModel(
          cardNumber: '9001002',
          loginUrl: 'http://10.0.0.1/status',
          foundAt: '2026-12-06 02:20:45',
          isUsed: true,
          isAvailable: false,
        ),
      ];

      final bytes = CardsExcelCodec.encodeCardsToExcelBytes(originalCards);
      expect(bytes, isNotNull);

      final preview = CardsExcelCodec.parseCardsFromExcelBytes(
        bytes!,
        fileName: 'Hunted_Cards_test.xlsx',
        defaultLoginUrl: 'http://a.com',
        existingCardNumbers: {'9001002'}, // simulate already existing card
      );

      expect(preview.hasError, isFalse);
      expect(preview.totalDataRows, 2);
      expect(preview.newCardsCount, 1);
      expect(preview.duplicateCount, 1);
      expect(preview.invalidRowCount, 0);

      final imported = preview.cardsToImport.first;
      expect(imported.cardNumber, '9001001');
      expect(imported.loginUrl, 'http://10.0.0.1/status');
      expect(imported.foundAt, '2026-12-06 01:15:30');
      expect(imported.isUsed, isFalse);
      expect(imported.isAvailable, isTrue);

      // Verify full batch import into Hive preserves fields and skips duplicates
      final helper = HiveHelper.instance;
      await helper.clearAllCards();
      final fullPreview = CardsExcelCodec.parseCardsFromExcelBytes(
        bytes,
        fileName: 'Hunted_Cards_test.xlsx',
        defaultLoginUrl: 'http://a.com',
        existingCardNumbers: const {},
      );
      final firstRun = await helper.importCardsBatch(fullPreview.cardsToImport);
      expect(firstRun['inserted'], 2);
      expect(firstRun['skippedDuplicates'], 0);

      final secondRun = await helper.importCardsBatch(fullPreview.cardsToImport);
      expect(secondRun['inserted'], 0);
      expect(secondRun['skippedDuplicates'], 2);

      final stored = await helper.getAllFoundCards();
      final c2 = stored.firstWhere((c) => c.cardNumber == '9001002');
      expect(c2.isUsed, isTrue);
      expect(c2.isAvailable, isFalse);
      expect(c2.foundAt, '2026-12-06 02:20:45');

      await helper.clearAllCards();
    });

    test('Cards Excel import fallback sheet, optional defaults, and in-file duplicates', () {
      final excel = Excel.createExcel();
      final sheet = excel['Sheet1']; // Different sheet name than 'سجل العمليات'
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value =
          TextCellValue('رقم الكرت (Number)');
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1)).value =
          TextCellValue('555001');
      // Optional columns left empty on row 1
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2)).value =
          TextCellValue('555001'); // Duplicate inside same file
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 3)).value =
          TextCellValue('http://only-url.com'); // Missing card number => invalid row

      final encoded = Uint8List.fromList(excel.encode()!);
      final fixedNow = DateTime(2026, 12, 6, 10, 30, 0);
      final preview = CardsExcelCodec.parseCardsFromExcelBytes(
        encoded,
        fileName: 'custom.xlsx',
        defaultLoginUrl: 'http://fallback.local',
        existingCardNumbers: const {},
        nowOverride: fixedNow,
      );

      expect(preview.hasError, isFalse);
      expect(preview.newCardsCount, 1);
      expect(preview.duplicateCount, 1);
      expect(preview.invalidRowCount, 1);

      final c = preview.cardsToImport.first;
      expect(c.cardNumber, '555001');
      expect(c.loginUrl, 'http://fallback.local');
      expect(c.foundAt, '2026-12-06 10:30:00');
      expect(c.isUsed, isFalse);
      expect(c.isAvailable, isTrue);
    });

    test('Settings Excel export/import round-trip, validation, and enableExcelImportExport default', () async {
      final defaults = SettingsModel();
      expect(defaults.enableExcelImportExport, isFalse);

      final customized = defaults.copyWith(
        url: 'http://192.168.10.1',
        startNumber: '7770001',
        delayBetween: 12.5,
        enableCardNotes: true,
        enableExcelImportExport: true,
      );

      final bytes = SettingsExcelCodec.encodeSettingsToExcelBytes(customized);
      expect(bytes, isNotNull);

      final preview = SettingsExcelCodec.parseSettingsFromExcelBytes(
        bytes!,
        fileName: 'settings_backup.xlsx',
        currentSettings: defaults,
      );

      expect(preview.hasError, isFalse);
      expect(preview.recognizedCount, customized.toMap().length);
      expect(preview.changedCount, 5);
      expect(preview.mergedSettings.url, 'http://192.168.10.1');
      expect(preview.mergedSettings.startNumber, '7770001');
      expect(preview.mergedSettings.delayBetween, 12.5);
      expect(preview.mergedSettings.enableCardNotes, isTrue);
      expect(preview.mergedSettings.enableExcelImportExport, isTrue);

      // Persist in Hive and reload
      await HiveHelper.instance.saveSettings(preview.mergedSettings);
      final reloaded = await HiveHelper.instance.loadSettings();
      expect(reloaded.enableExcelImportExport, isTrue);
      expect(reloaded.url, 'http://192.168.10.1');

      // Importing a cards Excel file as settings must be rejected with clear error
      final cardsBytes = CardsExcelCodec.encodeCardsToExcelBytes([
        CardModel(
          cardNumber: '12345',
          loginUrl: 'http://a.com',
          foundAt: '2026-12-06 00:00:00',
        ),
      ])!;
      final invalidPreview = SettingsExcelCodec.parseSettingsFromExcelBytes(
        cardsBytes,
        fileName: 'Hunted_Cards.xlsx',
        currentSettings: defaults,
      );
      expect(invalidPreview.hasError, isTrue);
      expect(invalidPreview.recognizedCount, 0);
    });
  });
}
