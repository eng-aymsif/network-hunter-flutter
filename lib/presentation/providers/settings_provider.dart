import 'package:flutter/foundation.dart';
import 'package:networking/core/utils/native_bridge.dart';
import 'package:networking/core/utils/settings_excel_codec.dart';
import 'package:networking/data/datasources/database_helper.dart';
import 'package:networking/data/models/settings_model.dart';

class SettingsProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;

  SettingsModel _settings = SettingsModel();
  bool _isLoaded = false;
  String? _savedLastNumber;
  Map<String, dynamic>? _lastExportResult;

  SettingsModel get settings => _settings;
  bool get isLoaded => _isLoaded;
  String? get savedLastNumber => _savedLastNumber;
  bool get hasSavedNumber => _savedLastNumber != null && _savedLastNumber!.trim().isNotEmpty;
  Map<String, dynamic>? get lastExportResult => _lastExportResult;

  SettingsProvider() {
    loadSettings();
  }

  Future<void> loadSettings() async {
    var loaded = await _db.loadSettings();
    // إذا كانت القيمة المحفوظة سابقاً 1 بسبب التقييد القديم، نعيدها إلى 0 (بلا توقف)
    if (loaded.maxAttempts == 1) {
      loaded = loaded.copyWith(maxAttempts: 0);
      await _db.saveSettings(loaded);
    }
    _settings = loaded;
    _savedLastNumber = await _db.getState('last_tested_number');
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> refreshSavedNumber() async {
    _savedLastNumber = await _db.getState('last_tested_number');
    notifyListeners();
  }

  void updateSettings(SettingsModel newSettings) {
    _settings = newSettings;
    notifyListeners();
  }

  Future<void> saveSettings(SettingsModel newSettings) async {
    _settings = newSettings;
    await _db.saveSettings(newSettings);
    notifyListeners();
  }

  Future<void> restoreDefaults() async {
    _settings = SettingsModel();
    await _db.saveSettings(_settings);
    notifyListeners();
  }

  /// تصدير كافة الإعدادات الحالية كملف Excel (.xlsx) في مجلد التنزيلات العام
  Future<bool> exportSettingsToExcel([SettingsModel? overrideSettings]) async {
    try {
      final target = overrideSettings ?? _settings;
      final bytes = SettingsExcelCodec.encodeSettingsToExcelBytes(target);
      if (bytes == null) return false;

      final now = DateTime.now();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final timeStr =
          '${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}-${now.second.toString().padLeft(2, '0')}';
      final fileName = 'Network_Hunter_Settings_${dateStr}_$timeStr.xlsx';
      const excelMime =
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

      final nativeRes = await NativeBridge.saveFileToPublicFolder(
        fileName: fileName,
        bytes: bytes,
        mimeType: excelMime,
      );

      if (nativeRes['success'] == true) {
        _lastExportResult = {
          'success': true,
          'fileName': fileName,
          'filePath': nativeRes['filePath']?.toString() ?? '',
          'sharePath': nativeRes['sharePath']?.toString() ??
              nativeRes['filePath']?.toString() ??
              '',
          'displayFolder': nativeRes['displayFolder']?.toString() ??
              'الملفات > التنزيلات (Download) > Network_Hunter',
          'exportedCount': target.toMap().length,
        };
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Export settings to Excel error: $e');
      return false;
    }
  }

  /// تحليل ملف إكسل الإعدادات وإعداد معاينة قبل تأكيد الاستيراد
  SettingsExcelImportPreview previewSettingsExcelImport({
    required Uint8List bytes,
    required String fileName,
  }) {
    return SettingsExcelCodec.parseSettingsFromExcelBytes(
      bytes,
      fileName: fileName,
      currentSettings: _settings,
    );
  }
}
