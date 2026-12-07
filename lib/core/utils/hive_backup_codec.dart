import 'dart:convert';
import 'dart:typed_data';

/// معاينة وتحقق من صلاحية ملف النسخة الاحتياطية لقاعدة بيانات Hive قبل الاستعادة
class HiveBackupPreview {
  final String fileName;
  final int schemaVersion;
  final String createdAt;
  final String appName;
  final int foundCardsCount;
  final int testedCardsCount;
  final int settingsCount;
  final int hunterStateCount;
  final int subscriptionCount;
  final Map<String, dynamic>? boxesData;
  final String? errorMessage;

  const HiveBackupPreview({
    required this.fileName,
    this.schemaVersion = 0,
    this.createdAt = '',
    this.appName = '',
    this.foundCardsCount = 0,
    this.testedCardsCount = 0,
    this.settingsCount = 0,
    this.hunterStateCount = 0,
    this.subscriptionCount = 0,
    this.boxesData,
    this.errorMessage,
  });

  bool get hasError => errorMessage != null && errorMessage!.isNotEmpty;

  int get totalRecords =>
      foundCardsCount +
      testedCardsCount +
      settingsCount +
      hunterStateCount +
      subscriptionCount;
}

/// ترميز وفك ترميز النسخة الاحتياطية الكاملة لجميع صناديق Hive بصيغة JSON
class HiveBackupCodec {
  static const int currentSchemaVersion = 1;
  static const String backupSignature = 'network_hunter_hive_backup';

  static const String keyFoundCards = 'found_cards_box';
  static const String keyTestedCards = 'tested_cards_box';
  static const String keySettings = 'settings_box';
  static const String keyHunterState = 'hunter_state_box';
  static const String keySubscription = 'subscription_box';

  /// تحويل خريطة بيانات الصناديق الخمسة إلى بايتات JSON (UTF-8) جاهزة للحفظ
  static Uint8List encodeBackupBytes(
    Map<String, dynamic> boxesData, {
    String appName = 'Network Hunter',
  }) {
    final sanitizedBoxes = _sanitizeForJson(boxesData) as Map<String, dynamic>;
    final envelope = <String, dynamic>{
      'signature': backupSignature,
      'schema_version': currentSchemaVersion,
      'app_name': appName,
      'created_at': DateTime.now().toIso8601String(),
      'boxes': sanitizedBoxes,
    };

    const encoder = JsonEncoder.withIndent('  ');
    final jsonString = encoder.convert(envelope);
    return Uint8List.fromList(utf8.encode(jsonString));
  }

  /// قراءة وفحص ملف النسخة الاحتياطية JSON وإرجاع ملخص المعاينة قبل الاستعادة
  static HiveBackupPreview parseBackupPreview({
    required Uint8List bytes,
    required String fileName,
  }) {
    if (bytes.isEmpty) {
      return HiveBackupPreview(
        fileName: fileName,
        errorMessage: 'الملف المختار فارغ ولا يحتوي على بيانات.',
      );
    }

    try {
      final rawText = utf8.decode(bytes, allowMalformed: false).trim();
      if (rawText.isEmpty) {
        return HiveBackupPreview(
          fileName: fileName,
          errorMessage: 'محتوى الملف فارغ.',
        );
      }

      final decoded = jsonDecode(rawText);
      if (decoded is! Map<String, dynamic>) {
        return HiveBackupPreview(
          fileName: fileName,
          errorMessage: 'بنية ملف النسخة الاحتياطية غير صالحة (يجب أن يكون كائن JSON).',
        );
      }

      final signature = decoded['signature']?.toString() ?? '';
      if (signature != backupSignature) {
        return HiveBackupPreview(
          fileName: fileName,
          errorMessage: 'هذا الملف ليس نسخة احتياطية صالحة لتطبيق Network Hunter.',
        );
      }

      final schemaVersion = (decoded['schema_version'] as num?)?.toInt() ?? 0;
      if (schemaVersion <= 0 || schemaVersion > currentSchemaVersion) {
        return HiveBackupPreview(
          fileName: fileName,
          errorMessage: 'إصدار النسخة الاحتياطية ($schemaVersion) غير مدعوم في هذا الإصدار من التطبيق.',
        );
      }

      final rawBoxes = decoded['boxes'];
      if (rawBoxes is! Map<String, dynamic>) {
        return HiveBackupPreview(
          fileName: fileName,
          errorMessage: 'قسم صناديق البيانات (boxes) مفقود أو تالف داخل الملف.',
        );
      }

      final foundCards = rawBoxes[keyFoundCards];
      final testedCards = rawBoxes[keyTestedCards];
      final settings = rawBoxes[keySettings];
      final hunterState = rawBoxes[keyHunterState];
      final subscription = rawBoxes[keySubscription];

      if ((foundCards != null && foundCards is! List) ||
          (testedCards != null && testedCards is! List) ||
          (settings != null && settings is! Map) ||
          (hunterState != null && hunterState is! Map) ||
          (subscription != null && subscription is! Map)) {
        return HiveBackupPreview(
          fileName: fileName,
          errorMessage: 'تنسيق أحد صناديق قاعدة البيانات داخل الملف غير متوافق.',
        );
      }

      return HiveBackupPreview(
        fileName: fileName,
        schemaVersion: schemaVersion,
        createdAt: decoded['created_at']?.toString() ?? '',
        appName: decoded['app_name']?.toString() ?? 'Network Hunter',
        foundCardsCount: (foundCards as List?)?.length ?? 0,
        testedCardsCount: (testedCards as List?)?.length ?? 0,
        settingsCount: (settings as Map?)?.length ?? 0,
        hunterStateCount: (hunterState as Map?)?.length ?? 0,
        subscriptionCount: (subscription as Map?)?.length ?? 0,
        boxesData: Map<String, dynamic>.from(rawBoxes),
      );
    } on FormatException catch (e) {
      return HiveBackupPreview(
        fileName: fileName,
        errorMessage: 'ملف JSON غير صالح أو تالف: ${e.message}',
      );
    } catch (e) {
      return HiveBackupPreview(
        fileName: fileName,
        errorMessage: 'تعذر قراءة ملف النسخة الاحتياطية: $e',
      );
    }
  }

  static dynamic _sanitizeForJson(dynamic value) {
    if (value == null || value is num || value is bool || value is String) {
      return value;
    }
    if (value is DateTime) {
      return value.toIso8601String();
    }
    if (value is List) {
      return value.map(_sanitizeForJson).toList();
    }
    if (value is Map) {
      final result = <String, dynamic>{};
      value.forEach((k, v) {
        result[k.toString()] = _sanitizeForJson(v);
      });
      return result;
    }
    return value.toString();
  }
}
