import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:networking/core/utils/hive_backup_codec.dart';
import 'package:networking/data/datasources/hive_helper.dart';
import 'package:networking/data/models/settings_model.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('hive_backup_test_');
    await HiveHelper.instance.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('HiveBackupCodec & HiveHelper Full Backup/Restore', () {
    test('round-trips all 5 Hive boxes accurately with full replace', () async {
      final hive = HiveHelper.instance;

      // 1. Populate all 5 boxes with sample data
      await hive.clearAllCards();
      await hive.clearAllTestedCards();
      await hive.clearSubscriptionData();

      await hive.saveFoundCard(
        '100200300',
        'http://10.0.0.1/login',
        notes: 'كرت اختبار أول',
      );
      await hive.saveFoundCard(
        '100200301',
        'http://10.0.0.1/login',
        notes: 'كرت اختبار ثاني',
      );
      await hive.recordTestedCard(
        cardNumber: '999888777',
        status: 'failed',
        portalMessage: 'invalid user',
      );
      await hive.saveSettings(
        SettingsModel(
          url: 'http://192.168.88.1',
          startNumber: '555000111',
          delayBetween: 12.5,
        ),
      );
      await hive.setState('last_tested_number', '999888777');
      await hive.setState('last_hunting_ssid', 'MyMikrotikNet');
      await hive.saveSubscriptionData({
        'device_id': 'DEV_TEST_12345',
        'status': 'active',
        'highest_seen_timestamp_ms': 1700000000000,
      });

      // 2. Export & encode to JSON bytes
      final exportedMap = await hive.exportFullBackupMap();
      final bytes = HiveBackupCodec.encodeBackupBytes(exportedMap);
      expect(bytes, isNotEmpty);

      // 3. Parse preview
      final preview = HiveBackupCodec.parseBackupPreview(
        bytes: bytes,
        fileName: 'test_backup.json',
      );
      expect(preview.hasError, isFalse);
      expect(preview.foundCardsCount, 2);
      expect(preview.testedCardsCount, 1);
      expect(preview.settingsCount, greaterThan(0));
      expect(preview.hunterStateCount, greaterThanOrEqualTo(2));
      expect(preview.subscriptionCount, 3);
      expect(preview.boxesData, isNotNull);

      // 4. Wipe / mutate existing database to simulate a different app instance
      await hive.clearAllCards();
      await hive.clearAllTestedCards();
      await hive.clearSubscriptionData();
      await hive.saveFoundCard('000000001', 'http://other.local');
      await hive.saveSettings(SettingsModel(url: 'http://different.local'));
      await hive.setState('last_tested_number', '000000000');

      // 5. Restore backup (full replace)
      await hive.restoreFullBackupMap(preview.boxesData!);

      // 6. Verify exact restoration and removal of pre-restore dummy data
      final restoredFound = await hive.getAllFoundCards();
      expect(restoredFound.length, 2);
      expect(
        restoredFound.map((c) => c.cardNumber).toSet(),
        {'100200300', '100200301'},
      );
      expect(
        restoredFound.any((c) => c.cardNumber == '000000001'),
        isFalse,
      );

      final restoredTested = await hive.getAllTestedCards();
      expect(restoredTested.length, 1);
      expect(restoredTested.first.cardNumber, '999888777');
      expect(await hive.isCardAlreadyTested('999888777'), isTrue);

      final restoredSettings = await hive.loadSettings();
      expect(restoredSettings.url, 'http://192.168.88.1');
      expect(restoredSettings.startNumber, '555000111');
      expect(restoredSettings.delayBetween, 12.5);

      expect(await hive.getState('last_tested_number'), '999888777');
      expect(await hive.getState('last_hunting_ssid'), 'MyMikrotikNet');

      final restoredSub = hive.getAllSubscriptionData();
      expect(restoredSub['device_id'], 'DEV_TEST_12345');
      expect(restoredSub['status'], 'active');
      expect(hive.getHighestSeenTimestamp(), 1700000000000);
    });

    test('rejects invalid or foreign JSON files gracefully', () {
      final invalidJson = Uint8List.fromList(utf8.encode('{not valid json'));
      final previewInvalid = HiveBackupCodec.parseBackupPreview(
        bytes: invalidJson,
        fileName: 'corrupt.json',
      );
      expect(previewInvalid.hasError, isTrue);

      final foreignJson = Uint8List.fromList(
        utf8.encode(jsonEncode({'foo': 'bar'})),
      );
      final previewForeign = HiveBackupCodec.parseBackupPreview(
        bytes: foreignJson,
        fileName: 'other.json',
      );
      expect(previewForeign.hasError, isTrue);
      expect(previewForeign.boxesData, isNull);
    });
  });
}
