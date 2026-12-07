import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:networking/core/constants/app_colors.dart';
import 'package:networking/core/services/subscription_service.dart';
import 'package:networking/core/utils/hive_backup_codec.dart';
import 'package:networking/core/utils/native_bridge.dart';
import 'package:networking/data/datasources/database_helper.dart';
import 'package:networking/data/models/settings_model.dart';
import 'package:networking/presentation/providers/cards_provider.dart';
import 'package:networking/presentation/providers/settings_provider.dart';
import 'package:networking/presentation/widgets/excel_dialogs.dart';

/// قسم النسخ الاحتياطي الكامل واستعادة قاعدة بيانات Hive (جميع الصناديق الـ 5)
class DatabaseBackupSection extends StatefulWidget {
  final ValueChanged<SettingsModel> onRestored;

  const DatabaseBackupSection({
    super.key,
    required this.onRestored,
  });

  @override
  State<DatabaseBackupSection> createState() => _DatabaseBackupSectionState();
}

class _DatabaseBackupSectionState extends State<DatabaseBackupSection> {
  bool _isBusy = false;

  Future<void> _handleCreateBackup() async {
    if (_isBusy) return;
    final shouldProceed = await ExcelDialogs.ensureStoragePermission(context);
    if (!shouldProceed || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final boxesData = await DatabaseHelper.instance.exportFullBackupMap();
      final bytes = HiveBackupCodec.encodeBackupBytes(boxesData);

      final now = DateTime.now();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final timeStr =
          '${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}-${now.second.toString().padLeft(2, '0')}';
      final fileName = 'Network_Hunter_Backup_${dateStr}_$timeStr.json';

      final saveRes = await NativeBridge.saveFileToPublicFolder(
        fileName: fileName,
        bytes: bytes,
        mimeType: 'application/json',
      );

      if (!mounted) return;
      if (saveRes['success'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '❌ تعذر حفظ النسخة الاحتياطية: ${saveRes['error'] ?? 'خطأ غير معروف'}',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }

      final foundCount = (boxesData[HiveBackupCodec.keyFoundCards] as List?)?.length ?? 0;
      final testedCount = (boxesData[HiveBackupCodec.keyTestedCards] as List?)?.length ?? 0;
      final displayFolder = saveRes['displayFolder']?.toString() ??
          'الملفات > التنزيلات (Download) > Network_Hunter';
      final sharePath = saveRes['sharePath']?.toString() ??
          saveRes['filePath']?.toString() ??
          '';

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.backup_rounded, color: AppColors.success),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تم إنشاء النسخة الاحتياطية بنجاح',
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
                'اسم الملف: $fileName',
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
              ),
              const SizedBox(height: 6),
              Text(
                'المسار: $displayFolder',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              const Divider(height: 18),
              Text(
                '• الكروت المصطادة: $foundCount\n'
                '• الكروت المجربة: $testedCount\n'
                '• تم تضمين الإعدادات، حالة الصياد، وبيانات الاشتراك.',
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 12),
              ),
            ],
          ),
          actions: [
            if (sharePath.isNotEmpty)
              TextButton.icon(
                icon: const Icon(Icons.share, size: 18),
                label: const Text('مشاركة الملف', style: TextStyle(fontFamily: 'Cairo')),
                onPressed: () {
                  NativeBridge.shareFile(
                    path: sharePath,
                    mimeType: 'application/json',
                    title: 'مشاركة نسخة احتياطية - Network Hunter',
                  );
                },
              ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('إغلاق', style: TextStyle(fontFamily: 'Cairo')),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '❌ حدث خطأ أثناء إنشاء النسخة الاحتياطية: $e',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _handleRestoreBackup() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);

    try {
      final pickRes = await NativeBridge.pickJsonFile();
      if (!mounted) return;

      if (pickRes['cancelled'] == true) return;
      if (pickRes['success'] != true || pickRes['bytes'] == null) {
        final err = pickRes['error']?.toString() ?? 'تعذر اختيار أو قراءة ملف النسخة الاحتياطية';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $err', style: const TextStyle(fontFamily: 'Cairo')),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }

      final rawBytes = pickRes['bytes'];
      final Uint8List bytes = rawBytes is Uint8List
          ? rawBytes
          : Uint8List.fromList(List<int>.from(rawBytes as List));
      final fileName = pickRes['fileName']?.toString() ?? 'backup.json';

      final preview = HiveBackupCodec.parseBackupPreview(
        bytes: bytes,
        fileName: fileName,
      );

      if (preview.hasError || preview.boxesData == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '⚠️ ${preview.errorMessage ?? 'ملف النسخة الاحتياطية غير صالح'}',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
            backgroundColor: AppColors.warning,
          ),
        );
        return;
      }

      final confirmed = await _showRestoreConfirmDialog(preview);
      if (confirmed != true || !mounted) return;

      await DatabaseHelper.instance.restoreFullBackupMap(preview.boxesData!);
      if (!mounted) return;

      final settingsProv = context.read<SettingsProvider>();
      final cardsProv = context.read<CardsProvider>();

      await settingsProv.loadSettings();
      await cardsProv.loadCards();
      await cardsProv.loadTestedCards(silent: true);
      SubscriptionService.instance.reloadLocalSubscription();

      widget.onRestored(settingsProv.settings);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✅ تمت استعادة النسخة الاحتياطية بنجاح (${preview.foundCardsCount} كرت مصطاد، ${preview.testedCardsCount} كرت مجرب)!',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '❌ فشلت عملية الاستعادة: $e',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<bool?> _showRestoreConfirmDialog(HiveBackupPreview preview) {
    final formattedDate = preview.createdAt.isNotEmpty
        ? preview.createdAt.replaceAll('T', ' ').split('.').first
        : 'غير محدد';

    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.restore_rounded, color: AppColors.warning),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'تأكيد استعادة النسخة الاحتياطية',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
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
              Text(
                'الملف: ${preview.fileName}',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'تاريخ الإنشاء: $formattedDate',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5,
                  color: Colors.grey,
                ),
              ),
              const Divider(height: 18),
              _previewRow('الكروت المصطادة', '${preview.foundCardsCount}'),
              _previewRow('الكروت المجربة', '${preview.testedCardsCount}'),
              _previewRow('عناصر الإعدادات', '${preview.settingsCount}'),
              _previewRow('حالة الصياد', '${preview.hunterStateCount}'),
              _previewRow('بيانات الاشتراك', '${preview.subscriptionCount}'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.4),
                  ),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تنبيه: ستقوم الاستعادة بتصفير جميع البيانات الحالية واستبدالها بالكامل بمحتوى هذه النسخة الاحتياطية.',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          color: AppColors.danger,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.restore, size: 18),
            label: const Text(
              'استبدال واستعادة الآن',
              style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
  }

  Widget _previewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.storage_rounded, size: 18, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'النسخ الاحتياطي واستعادة قاعدة البيانات الكاملة (Hive)',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            const Text(
              'احفظ نسخة احتياطية كاملة بملف JSON واحد تشمل جميع صناديق التطبيق (الكروت المصطادة، الكروت المجربة، الإعدادات، حالة الصياد، وبيانات الاشتراك) لنقلها بين نسخة Release و Debug أو استعادتها في أي وقت.',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: _isBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.backup_outlined, size: 18),
                    label: const Text(
                      'نسخ احتياطي (JSON)',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: _isBusy ? null : _handleCreateBackup,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.warning,
                      side: const BorderSide(color: AppColors.warning),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: const Icon(Icons.restore_page_outlined, size: 18),
                    label: const Text(
                      'استعادة نسخة (JSON)',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: _isBusy ? null : _handleRestoreBackup,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
