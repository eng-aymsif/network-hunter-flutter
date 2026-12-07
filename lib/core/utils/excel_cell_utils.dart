import 'package:excel/excel.dart';

/// Shared helper utilities for safely reading Excel cells as trimmed strings.
class ExcelCellUtils {
  const ExcelCellUtils._();

  static Data? getCell(List<Data?> row, int index) {
    if (index < 0 || index >= row.length) return null;
    return row[index];
  }

  static String cellToString(Data? cell) {
    final val = cell?.value;
    if (val == null) return '';

    return switch (val) {
      TextCellValue(:final value) => value.toString().trim(),
      IntCellValue(:final value) => value.toString().trim(),
      DoubleCellValue(:final value) =>
        value == value.truncateToDouble()
            ? value.toInt().toString()
            : value.toString().trim(),
      BoolCellValue(:final value) => value ? '1' : '0',
      DateCellValue(:final year, :final month, :final day) =>
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}',
      TimeCellValue(:final hour, :final minute, :final second) =>
        '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}:${second.toString().padLeft(2, '0')}',
      DateTimeCellValue(
        :final year,
        :final month,
        :final day,
        :final hour,
        :final minute,
        :final second,
      ) =>
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')} '
            '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}:${second.toString().padLeft(2, '0')}',
      FormulaCellValue(:final formula) => formula.trim(),
    };
  }
}
