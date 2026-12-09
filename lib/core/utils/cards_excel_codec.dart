import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:networking/core/utils/excel_cell_utils.dart';
import 'package:networking/data/models/card_model.dart';

class ExcelImportPreview {
  final String fileName;
  final List<CardModel> cardsToImport;
  final int duplicateCount;
  final int invalidRowCount;
  final int totalDataRows;
  final String? errorMessage;

  const ExcelImportPreview({
    required this.fileName,
    required this.cardsToImport,
    required this.duplicateCount,
    required this.invalidRowCount,
    required this.totalDataRows,
    this.errorMessage,
  });

  bool get hasError => errorMessage != null && errorMessage!.isNotEmpty;
  int get newCardsCount => cardsToImport.length;
}

/// وحدة موحدة لتصدير واستيراد الكروت عبر ملفات Excel (.xlsx)
/// تضمن تطابق ترتيب الأعمدة 100% بين التصدير والاستيراد.
class CardsExcelCodec {
  static const String sheetName = 'سجل العمليات';

  static const List<String> headers = [
    'رقم الكرت (Number)',
    'الرابط (URL)',
    'التاريخ (Date)',
    'الوقت (Time)',
    'مستخدم',
    'حالة التوافر',
    'اسم الشبكة (Wi-Fi)',
  ];

  static const List<double> colWidths = [20.0, 30.0, 15.0, 13.0, 13.0, 15.0, 22.0];

  /// توليد ملف قالب Excel (.xlsx) للاستيراد بنفس ترتيب الأعمدة الستة
  /// مع خيار إضافة صف بيانات تجريبي (Example) لتوضيح الصيغة للمستخدم.
  static Uint8List? encodeTemplateToExcelBytes({
    bool includeExampleRow = true,
    String defaultLoginUrl = 'http://a.com',
    DateTime? nowOverride,
  }) {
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

    if (includeExampleRow) {
      final now = nowOverride ?? DateTime.now();
      final dateStr =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final timeStr =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
      final safeUrl = defaultLoginUrl.trim().isNotEmpty
          ? defaultLoginUrl.trim()
          : 'http://a.com';

      final exampleStyle = CellStyle(
        fontFamily: 'Arial',
        fontSize: 11,
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      );

      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1))
        ..value = TextCellValue('1234567890')
        ..cellStyle = exampleStyle;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 1))
        ..value = TextCellValue(safeUrl)
        ..cellStyle = exampleStyle;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 1))
        ..value = TextCellValue(dateStr)
        ..cellStyle = exampleStyle;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: 1))
        ..value = TextCellValue(timeStr)
        ..cellStyle = exampleStyle;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 1))
        ..value = IntCellValue(0)
        ..cellStyle = exampleStyle;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: 1))
        ..value = TextCellValue('متاح')
        ..cellStyle = exampleStyle;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: 1))
        ..value = TextCellValue('My_WiFi_Network')
        ..cellStyle = exampleStyle;
    }

    final encoded = excel.encode();
    if (encoded == null) return null;
    return Uint8List.fromList(encoded);
  }

  static Uint8List? encodeCardsToExcelBytes(List<CardModel> cards) {
    if (cards.isEmpty) return null;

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

    final dataStyle = CellStyle(
      fontFamily: 'Arial',
      fontSize: 11,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
    );

    for (int i = 0; i < cards.length; i++) {
      final c = cards[i];
      final rowIndex = i + 1;

      final parts = c.foundAt.trim().split(RegExp(r'\s+'));
      final dateStr = parts.isNotEmpty ? parts[0] : c.foundAt;
      final timeStr = parts.length > 1 ? parts[1] : '';

      // عمود 0: رقم الكرت
      sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex),
      )
        ..value = TextCellValue(c.cardNumber)
        ..cellStyle = dataStyle;

      // عمود 1: الرابط
      sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex),
      )
        ..value = TextCellValue(c.loginUrl)
        ..cellStyle = dataStyle;

      // عمود 2: التاريخ
      sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex),
      )
        ..value = TextCellValue(dateStr)
        ..cellStyle = dataStyle;

      // عمود 3: الوقت
      sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIndex),
      )
        ..value = TextCellValue(timeStr)
        ..cellStyle = dataStyle;

      // عمود 4: مستخدم (1 أو 0)
      sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rowIndex),
      )
        ..value = IntCellValue(c.isUsed ? 1 : 0)
        ..cellStyle = dataStyle;

      // عمود 5: حالة التوافر
      final availLabel = c.isAvailable == null
          ? 'غير مفحوص'
          : (c.isAvailable! ? 'متاح' : 'غير متاح');
      sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: rowIndex),
      )
        ..value = TextCellValue(availLabel)
        ..cellStyle = dataStyle;

      // عمود 6: اسم الشبكة (Wi-Fi)
      sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: rowIndex),
      )
        ..value = TextCellValue(c.wifiName)
        ..cellStyle = dataStyle;
    }

    final encoded = excel.encode();
    if (encoded == null) return null;
    return Uint8List.fromList(encoded);
  }

  static ExcelImportPreview parseCardsFromExcelBytes(
    Uint8List bytes, {
    required String fileName,
    required String defaultLoginUrl,
    required Set<String> existingCardNumbers,
    bool skipFirstRow = true,
    DateTime? nowOverride,
  }) {
    try {
      final excel = Excel.decodeBytes(bytes);
      if (excel.tables.isEmpty) {
        return ExcelImportPreview(
          fileName: fileName,
          cardsToImport: const [],
          duplicateCount: 0,
          invalidRowCount: 0,
          totalDataRows: 0,
          errorMessage: 'ملف الإكسل فارغ ولا يحتوي على أي أوراق عمل.',
        );
      }

      // قراءة ورقة «سجل العمليات» إن وُجدت، وإلا أول ورقة متاحة
      final sheet = excel.tables[sheetName] ?? excel.tables.values.first;
      final rows = sheet.rows;
      if (rows.isEmpty) {
        return ExcelImportPreview(
          fileName: fileName,
          cardsToImport: const [],
          duplicateCount: 0,
          invalidRowCount: 0,
          totalDataRows: 0,
          errorMessage: 'ورقة العمل في ملف الإكسل فارغة.',
        );
      }

      // القراءة تعتمد كلياً على ترتيب الأعمدة (0..5) بغض النظر عن أسماء العناوين
      final startRow = skipFirstRow ? 1 : 0;
      final now = nowOverride ?? DateTime.now();
      final defaultFoundAt = _formatDateTime(now);
      final normalizedDefaultUrl =
          defaultLoginUrl.trim().isNotEmpty ? defaultLoginUrl.trim() : 'http://a.com';

      final existingSet = <String>{
        for (final n in existingCardNumbers) n.trim(),
      };
      final seenInFile = <String>{};

      final cardsToImport = <CardModel>[];
      int duplicateCount = 0;
      int invalidRowCount = 0;
      int totalDataRows = 0;

      for (int r = startRow; r < rows.length; r++) {
        final row = rows[r];

        final col0 = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 0));
        final col1 = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 1));
        final col2 = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 2));
        final col3 = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 3));
        final col4 = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 4));
        final col5 = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 5));
        final col6 = ExcelCellUtils.cellToString(ExcelCellUtils.getCell(row, 6));

        // تجاهل الصفوف الفارغة تماماً
        if (col0.isEmpty &&
            col1.isEmpty &&
            col2.isEmpty &&
            col3.isEmpty &&
            col4.isEmpty &&
            col5.isEmpty &&
            col6.isEmpty) {
          continue;
        }

        totalDataRows++;

        if (col0.isEmpty) {
          invalidRowCount++;
          continue;
        }

        if (existingSet.contains(col0) || seenInFile.contains(col0)) {
          duplicateCount++;
          continue;
        }
        seenInFile.add(col0);

        final loginUrl = col1.isNotEmpty ? col1 : normalizedDefaultUrl;
        final foundAt = _buildFoundAt(col2, col3, defaultFoundAt);
        final isUsed = _parseUsed(col4);
        final isAvailable = _parseAvailable(col5);

        cardsToImport.add(
          CardModel(
            cardNumber: col0,
            loginUrl: loginUrl,
            foundAt: foundAt,
            isUsed: isUsed,
            isAvailable: isAvailable,
            wifiName: col6.trim(),
          ),
        );
      }

      if (totalDataRows == 0) {
        return ExcelImportPreview(
          fileName: fileName,
          cardsToImport: const [],
          duplicateCount: 0,
          invalidRowCount: 0,
          totalDataRows: 0,
          errorMessage: 'لم يتم العثور على أي صفوف بيانات في ملف الإكسل.',
        );
      }

      return ExcelImportPreview(
        fileName: fileName,
        cardsToImport: cardsToImport,
        duplicateCount: duplicateCount,
        invalidRowCount: invalidRowCount,
        totalDataRows: totalDataRows,
      );
    } catch (e) {
      return ExcelImportPreview(
        fileName: fileName,
        cardsToImport: const [],
        duplicateCount: 0,
        invalidRowCount: 0,
        totalDataRows: 0,
        errorMessage: 'تعذر قراءة ملف الإكسل. تأكد من أن الملف بصيغة (.xlsx) صالحة.',
      );
    }
  }

  static String _buildFoundAt(
    String dateStr,
    String timeStr,
    String defaultFoundAt,
  ) {
    if (dateStr.isEmpty && timeStr.isEmpty) {
      return defaultFoundAt;
    }
    if (dateStr.isNotEmpty && timeStr.isNotEmpty) {
      if (dateStr.contains(' ')) return dateStr;
      return '$dateStr $timeStr';
    }
    if (dateStr.isNotEmpty) {
      return dateStr;
    }
    final defaultDate = defaultFoundAt.split(' ').first;
    return '$defaultDate $timeStr';
  }

  static bool _parseUsed(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.isEmpty) return false;
    return s == '1' ||
        s == 'true' ||
        s == 'yes' ||
        s == 'نعم' ||
        s == 'مستخدم' ||
        s == 'used';
  }

  static bool? _parseAvailable(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.isEmpty ||
        s == 'unchecked' ||
        s == 'unknown' ||
        s == '-' ||
        s.contains('غير مفحوص') ||
        s.contains('لم يفحص')) {
      return null;
    }
    if (s == '0' ||
        s == 'false' ||
        s == 'no' ||
        s == 'لا' ||
        s == 'unavailable' ||
        s.contains('غير متاح')) {
      return false;
    }
    return true;
  }

  static String _formatDateTime(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}:'
        '${dt.second.toString().padLeft(2, '0')}';
  }
}
