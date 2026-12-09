import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:networking/core/utils/excel_cell_utils.dart';
import 'package:networking/data/models/settings_model.dart';

class SettingsExcelImportPreview {
  final String fileName;
  final SettingsModel mergedSettings;
  final int recognizedCount;
  final int changedCount;
  final int ignoredRowCount;
  final String? errorMessage;

  const SettingsExcelImportPreview({
    required this.fileName,
    required this.mergedSettings,
    required this.recognizedCount,
    required this.changedCount,
    required this.ignoredRowCount,
    this.errorMessage,
  });

  bool get hasError => errorMessage != null && errorMessage!.isNotEmpty;
}

/// وحدة تصدير واستيراد إعدادات التطبيق عبر ملفات Excel (.xlsx)
class SettingsExcelCodec {
  static const String sheetName = 'إعدادات التطبيق';

  static const List<String> headers = [
    'المفتاح (Key)',
    'الوصف (Description)',
    'القيمة (Value)',
  ];

  static const List<double> colWidths = [30.0, 38.0, 32.0];

  static const Map<String, String> keyDescriptions = {
    'URL': 'رابط بوابة الدخول (URL)',
    'LOGIN_PATH': 'مسار تسجيل الدخول (LOGIN_PATH)',
    'LOGOUT_PATH': 'مسار تسجيل الخروج (LOGOUT_PATH)',
    'START_NUMBER': 'رقم كارت البداية (START_NUMBER)',
    'MAX_ATTEMPTS': 'الحد الأقصى للمحاولات (0 = مستمر)',
    'DELAY_BETWEEN': 'الانتظار بين المحاولات (ثوانٍ)',
    'NAV_TIMEOUT': 'مهلة انتظار الطلب (ms)',
    'POST_NAV_WAIT': 'انتظار التحقق بعد الإرسال (ثوانٍ)',
    'UNBAN_ON_ERROR': 'فك الحظر التلقائي عند الخطأ (1/0)',
    'UNBAN_MAX_RETRIES': 'أقصى محاولات فك الحظر',
    'UNBAN_COOLDOWN': 'الانتظار بعد فك الحظر (ثوانٍ)',
    'MAX_CONSECUTIVE_ERRORS': 'الحد الأقصى للأخطاء المتتالية',
    'RESUME_SAVED': 'استئناف من آخر رقم محفوظ (1/0)',
    'USERNAME_FIELD': 'اسم حقل المستخدم',
    'PASSWORD_FIELD': 'اسم حقل كلمة المرور',
    'CUSTOM_PASSWORD': 'كلمة مرور مخصصة',
    'USE_WEBVIEW': 'استخدام محرك المتصفح WebKit (1/0)',
    'INJECT_SALEEM': 'حقن واستدعاء دالة saleem() (1/0)',
    'INJECT_SAVE_USERNAME': 'حقن واستدعاء دالة saveUsername() (1/0)',
    'USE_POPUP_SUBMIT': 'آلية الإرسال عبر نافذة منبثقة (1/0)',
    'SKIP_ALREADY_TESTED': 'تخطي الكروت المختبرة مسبقاً (1/0)',
    'AUTO_LOGIN_WITH_HUNTED_CARDS': 'الاتصال التلقائي بالكروت المصطادة (1/0)',
    'AUTO_LOGIN_CHECK_INTERVAL': 'فاصل فحص الاتصال التلقائي (ثوانٍ)',
    'SUCCESS_SOUND_URI': 'معرّف صوت تنبيه النجاح',
    'SUCCESS_SOUND_NAME': 'اسم صوت تنبيه النجاح',
    'SUCCESS_SOUND_VOLUME': 'مستوى صوت تنبيه النجاح (0.0 - 1.0)',
    'SUCCESS_SOUND_MUTED': 'كتم صوت تنبيه النجاح (1/0)',
    'SUCCESS_VIBRATION_ENABLED': 'تفعيل الاهتزاز عند النجاح (1/0)',
    'ERROR_SOUND_URI': 'معرّف صوت تنبيه الخطأ/الحظر',
    'ERROR_SOUND_NAME': 'اسم صوت تنبيه الخطأ/الحظر',
    'ERROR_SOUND_VOLUME': 'مستوى صوت تنبيه الخطأ (0.0 - 1.0)',
    'ERROR_SOUND_MUTED': 'كتم صوت تنبيه الخطأ (1/0)',
    'ERROR_VIBRATION_ENABLED': 'تفعيل الاهتزاز عند الخطأ (1/0)',
    'ENABLE_CARD_NOTES': 'تمكين ملاحظات الكرت (1/0)',
    'ENABLE_EXCEL_IMPORT_EXPORT': 'تمكين استيراد وتصدير الكروت عبر Excel (1/0)',
    'ENABLE_CARD_WIFI_NAME': 'تمكين ربط الكروت باسم شبكة الواي فاي وفلترتها ومطابقتها (1/0)',
    'ENABLE_CONNECTION_SPEED': 'تفعيل تحديد سرعة الاستخدام عند الاتصال (1/0)',
    'CONNECTION_SPEED_VALUE': 'قيمة سرعة الاستخدام (مثل 256k/768k)',
    'SPEED_FIELD': 'اسم حقل سرعة الاستخدام في البوابة (الافتراضي speed)',
    'FAST_AVAILABILITY_LOGOUT': 'تسريع الخروج عبر /logout بعد نجاح فحص التوافر (1/0)',
    'SKIP_DELAY_AFTER_SUCCESS_AVAILABILITY': 'إلغاء الانتظار بعد نجاح الكرت في فحص التوافر (1/0)',
    'FAST_HUNTING_LOGOUT': 'تفعيل الخروج السريع عبر /logout في الفحص العادي (1/0)',
    'SKIP_DELAY_AFTER_SUCCESS_HUNTING': 'إلغاء الانتظار بعد نجاح الكرت في الفحص العادي (1/0)',
  };

  static Uint8List? encodeSettingsToExcelBytes(SettingsModel settings) {
    final excel = Excel.createExcel();
    excel.rename('Sheet1', sheetName);
    final sheet = excel[sheetName];

    final headerStyle = CellStyle(
      bold: true,
      fontFamily: 'Arial',
      fontSize: 12,
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      backgroundColorHex: ExcelColor.fromHexString('#1F4E78'),
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
    );

    for (int col = 0; col < headers.length; col++) {
      sheet.setColumnWidth(col, colWidths[col]);
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 0),
      );
      cell.value = TextCellValue(headers[col]);
      cell.cellStyle = headerStyle;
    }

    final keyStyle = CellStyle(
      bold: true,
      fontFamily: 'Arial',
      fontSize: 11,
      horizontalAlign: HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
    );

    final descStyle = CellStyle(
      fontFamily: 'Arial',
      fontSize: 11,
      horizontalAlign: HorizontalAlign.Right,
      verticalAlign: VerticalAlign.Center,
    );

    final valStyle = CellStyle(
      fontFamily: 'Arial',
      fontSize: 11,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
    );

    final map = settings.toMap();
    int rowIndex = 1;
    for (final entry in map.entries) {
      sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex),
      )
        ..value = TextCellValue(entry.key)
        ..cellStyle = keyStyle;

      sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex),
      )
        ..value = TextCellValue(keyDescriptions[entry.key] ?? entry.key)
        ..cellStyle = descStyle;

      sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex),
      )
        ..value = TextCellValue(entry.value)
        ..cellStyle = valStyle;

      rowIndex++;
    }

    final encoded = excel.encode();
    if (encoded == null) return null;
    return Uint8List.fromList(encoded);
  }

  static SettingsExcelImportPreview parseSettingsFromExcelBytes(
    Uint8List bytes, {
    required String fileName,
    required SettingsModel currentSettings,
  }) {
    try {
      final excel = Excel.decodeBytes(bytes);
      if (excel.tables.isEmpty) {
        return SettingsExcelImportPreview(
          fileName: fileName,
          mergedSettings: currentSettings,
          recognizedCount: 0,
          changedCount: 0,
          ignoredRowCount: 0,
          errorMessage: 'ملف الإكسل فارغ ولا يحتوي على أي أوراق عمل.',
        );
      }

      final sheet = excel.tables[sheetName] ?? excel.tables.values.first;
      final rows = sheet.rows;
      if (rows.isEmpty) {
        return SettingsExcelImportPreview(
          fileName: fileName,
          mergedSettings: currentSettings,
          recognizedCount: 0,
          changedCount: 0,
          ignoredRowCount: 0,
          errorMessage: 'ورقة العمل في ملف الإكسل فارغة.',
        );
      }

      final startRow = _isHeaderRow(rows.first) ? 1 : 0;
      final currentMap = currentSettings.toMap();
      final validKeys = currentMap.keys.toSet();
      final mergedMap = Map<String, String>.from(currentMap);

      int recognizedCount = 0;
      int ignoredRowCount = 0;
      final seenKeys = <String>{};

      for (int r = startRow; r < rows.length; r++) {
        final row = rows[r];
        final rawKey = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 0));
        final rawDesc = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 1));
        final rawVal = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 2));

        if (rawKey.isEmpty && rawDesc.isEmpty && rawVal.isEmpty) {
          continue;
        }

        final normalizedKey = rawKey.trim().toUpperCase();
        if (!validKeys.contains(normalizedKey)) {
          ignoredRowCount++;
          continue;
        }

        // دعم تنسيق من عمودين (Key, Value) أو 3 أعمدة (Key, Description, Value)
        final effectiveValue =
            row.length >= 3 ? rawVal : rawDesc;

        mergedMap[normalizedKey] = effectiveValue;
        if (seenKeys.add(normalizedKey)) {
          recognizedCount++;
        }
      }

      if (recognizedCount == 0) {
        return SettingsExcelImportPreview(
          fileName: fileName,
          mergedSettings: currentSettings,
          recognizedCount: 0,
          changedCount: 0,
          ignoredRowCount: ignoredRowCount,
          errorMessage:
              'لم يتم العثور على أي مفاتيح إعدادات صالحة في هذا الملف. تأكد من اختيار ملف إعدادات مُصدّر من التطبيق.',
        );
      }

      final mergedSettings = SettingsModel.fromMap(mergedMap);
      final normalizedNewMap = mergedSettings.toMap();

      int changedCount = 0;
      for (final key in validKeys) {
        if (currentMap[key] != normalizedNewMap[key]) {
          changedCount++;
        }
      }

      return SettingsExcelImportPreview(
        fileName: fileName,
        mergedSettings: mergedSettings,
        recognizedCount: recognizedCount,
        changedCount: changedCount,
        ignoredRowCount: ignoredRowCount,
      );
    } catch (_) {
      return SettingsExcelImportPreview(
        fileName: fileName,
        mergedSettings: currentSettings,
        recognizedCount: 0,
        changedCount: 0,
        ignoredRowCount: 0,
        errorMessage:
            'تعذر قراءة ملف الإعدادات. تأكد من أن الملف بصيغة (.xlsx) صالحة.',
      );
    }
  }

  static bool _isHeaderRow(List<Data?> row) {
    final c0 = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 0)).toLowerCase();
    final c2 = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 2)).toLowerCase();
    return c0.contains('المفتاح') ||
        c0.contains('key') ||
        c2.contains('القيمة') ||
        c2.contains('value');
  }
}
