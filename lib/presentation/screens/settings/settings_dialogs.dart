import 'package:flutter/material.dart';
import 'package:networking/core/constants/app_colors.dart';
import 'package:networking/core/utils/settings_excel_codec.dart';

/// Shared dialogs used inside SettingsTab.
class SettingsDialogs {
  const SettingsDialogs._();

  static void showFieldHelpDialog({
    required BuildContext context,
    required String title,
    required String description,
    required String impact,
    String? example,
    IconData icon = Icons.info_outline,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHelpSection(
                title: 'ما هي هذه الخاصية؟',
                content: description,
                color: AppColors.primary,
                icon: Icons.lightbulb_outline,
              ),
              const SizedBox(height: 12),
              _buildHelpSection(
                title: 'التأثير أثناء الفحص',
                content: impact,
                color: AppColors.accent,
                icon: Icons.tune,
              ),
              if (example != null && example.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildHelpSection(
                  title: 'مثال أو القيمة الموصى بها',
                  content: example,
                  color: AppColors.success,
                  icon: Icons.tips_and_updates_outlined,
                ),
              ],
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'حسناً، فهمت',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildHelpSection({
    required String title,
    required String content,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            content,
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  static Future<bool?> showSettingsImportPreviewDialog(
    BuildContext context,
    SettingsExcelImportPreview preview,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.upload_file_rounded, color: AppColors.primary, size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'معاينة استيراد الإعدادات',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '📄 الملف: ${preview.fileName}',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildImportStatRow(
              'إعدادات تم التعرف عليها',
              '${preview.recognizedCount}',
              AppColors.primary,
            ),
            _buildImportStatRow(
              'إعدادات ستتغير قيمتها',
              '${preview.changedCount}',
              AppColors.success,
            ),
            if (preview.ignoredRowCount > 0)
              _buildImportStatRow(
                'صفوف غير معروفة (سيتم تجاهلها)',
                '${preview.ignoredRowCount}',
                AppColors.warning,
              ),
            const SizedBox(height: 10),
            const Text(
              'سيتم استبدال الإعدادات الحالية بالقيم المستوردة وحفظها فوراً في قاعدة البيانات.',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                color: Colors.grey,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text(
              'تأكيد واستيراد الإعدادات',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.bold,
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
  }

  static Widget _buildImportStatRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
