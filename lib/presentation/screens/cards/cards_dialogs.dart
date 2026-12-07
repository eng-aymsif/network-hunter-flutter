import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:networking/core/constants/app_colors.dart';
import 'package:networking/core/utils/cards_excel_codec.dart';
import 'package:networking/core/utils/native_bridge.dart';
import 'package:networking/data/models/card_model.dart';
import 'package:networking/presentation/providers/cards_provider.dart';
import 'package:networking/presentation/providers/engine_provider.dart';
import 'package:networking/presentation/providers/logs_provider.dart';
import 'package:networking/presentation/providers/settings_provider.dart';
import 'package:networking/presentation/widgets/excel_dialogs.dart';

/// Dialogs and modal sheets for the Cards tab.
class CardsDialogs {
  const CardsDialogs._();

  static void showCardOptionsSheet(
    BuildContext context,
    CardModel card,
    CardsProvider cardsProv,
    SettingsProvider settingsProv,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bottomInset = MediaQuery.of(ctx).padding.bottom;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.88,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            bottom: true,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                14,
                12,
                14,
                (bottomInset > 0 ? bottomInset : 20) + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.credit_card_rounded,
                            color: AppColors.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'إجراءات الكرت: ${card.cardNumber}',
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 16),

                  // 1. الاتصال وتسجيل الدخول بالكرت الآن
                  ListTile(
                    leading: const Icon(Icons.wifi, color: AppColors.success),
                    title: const Text(
                      'الاتصال وتسجيل الدخول بالكرت الآن',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: const Text(
                      'تسجيل الدخول في بوابة الشبكة وإبقاء الجلسة نشطة لتصفح الإنترنت.',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11),
                    ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'جاري الاتصال وتسجيل الدخول بالكرت: ${card.cardNumber}...',
                            style: const TextStyle(fontFamily: 'Cairo'),
                          ),
                        ),
                      );
                      final ok = await cardsProv.loginAndConnectWithCard(
                        card,
                        settingsProv.settings,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? '🎉 تم الاتصال وتسجيل الدخول بنجاح! أنت الآن متصل بالإنترنت.'
                                  : '❌ تعذر تسجيل الدخول بالكرت (الكرت غير صالح أو البوابة رفضت الطلب)',
                              style: const TextStyle(fontFamily: 'Cairo'),
                            ),
                            backgroundColor:
                                ok ? AppColors.success : AppColors.danger,
                          ),
                        );
                      }
                    },
                  ),

                  // 2. فحص توفر وصلاحية الكرت
                  ListTile(
                    leading: const Icon(
                      Icons.check_circle_outline,
                      color: AppColors.primary,
                    ),
                    title: const Text(
                      'فحص توفر وصلاحية الكرت',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: const Text(
                      'التحقق من عمل الكرت دون حجز الجلسة (تسجيل دخول ثم خروج فوري).',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11),
                    ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final engineProv = context.read<EngineProvider>();
                      if (engineProv.isRunning) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              '⚠️ يرجى إيقاف المحرك أولاً قبل تشغيل فحص توافر الكرت',
                              style: TextStyle(fontFamily: 'Cairo'),
                            ),
                            backgroundColor: AppColors.warning,
                          ),
                        );
                        return;
                      }
                      if (cardsProv.isCheckingBatch) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              '⚠️ توجد عملية فحص توافر قيد التنفيذ حالياً',
                              style: TextStyle(fontFamily: 'Cairo'),
                            ),
                            backgroundColor: AppColors.warning,
                          ),
                        );
                        return;
                      }
                      final logsProv = context.read<LogsProvider>();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'جاري فحص توافر الكرت: ${card.cardNumber}...',
                            style: const TextStyle(fontFamily: 'Cairo'),
                          ),
                        ),
                      );
                      final ok = await cardsProv.checkSingleCardAvailability(
                        card,
                        settingsProv.settings,
                        onLog: (m) => logsProv.addLog(m),
                      );
                      if (context.mounted && ok != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? '✓ الكرت ${card.cardNumber} متاح وصالح للاستخدام!'
                                  : '❌ الكرت ${card.cardNumber} غير متاح أو منتهي الصلاحية',
                              style: const TextStyle(fontFamily: 'Cairo'),
                            ),
                            backgroundColor:
                                ok ? AppColors.success : AppColors.danger,
                          ),
                        );
                      }
                    },
                  ),

                  // 3. نسخ الرقم
                  ListTile(
                    leading: const Icon(Icons.copy, color: AppColors.accent),
                    title: const Text(
                      'نسخ رقم الكرت',
                      style: TextStyle(fontFamily: 'Cairo'),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      cardsProv.copyCardNumber(card.cardNumber);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'تم نسخ الرقم: ${card.cardNumber}',
                            style: const TextStyle(fontFamily: 'Cairo'),
                          ),
                        ),
                      );
                    },
                  ),

                  // 4. مشاركة منسقة
                  ListTile(
                    leading: const Icon(Icons.share, color: AppColors.accent),
                    title: const Text(
                      'مشاركة بيانات الكرت',
                      style: TextStyle(fontFamily: 'Cairo'),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      cardsProv.shareFormattedCards(targetList: [card]);
                    },
                  ),

                  // 5. ملاحظات الكرت
                  if (settingsProv.settings.enableCardNotes)
                    ListTile(
                      leading: const Icon(
                        Icons.edit_note_rounded,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        card.notes.isEmpty
                            ? 'إضافة ملاحظة للكرت'
                            : 'تعديل ملاحظة الكرت',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        card.notes.isEmpty
                            ? 'كتابة ملاحظة مخصصة تظهر على بطاقة الكرت.'
                            : card.notes,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontFamily: 'Cairo', fontSize: 11),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        showEditCardNotesDialog(context, card, cardsProv);
                      },
                    ),

                  // 6. تبديل حالة الاستخدام
                  ListTile(
                    leading: Icon(
                      card.isUsed ? Icons.undo : Icons.check,
                      color: AppColors.purple,
                    ),
                    title: Text(
                      card.isUsed
                          ? 'تعيين كـ غير مستخدم'
                          : 'تعيين كـ مستخدم',
                      style: const TextStyle(fontFamily: 'Cairo'),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      if (card.id != null) cardsProv.toggleUsed(card.id!);
                    },
                  ),

                  // 7. حذف الكرت
                  ListTile(
                    leading: const Icon(
                      Icons.delete_outline,
                      color: AppColors.danger,
                    ),
                    title: const Text(
                      'حذف الكرت',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        color: AppColors.danger,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      if (card.id != null) {
                        confirmDeleteCard(
                          context,
                          cardsProv,
                          card.id!,
                          card.cardNumber,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static Future<void> showEditCardNotesDialog(
    BuildContext context,
    CardModel card,
    CardsProvider cardsProv,
  ) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _EditCardNotesDialog(
        cardNumber: card.cardNumber,
        initialNotes: card.notes,
      ),
    );
    if (result == null || card.id == null) return;

    await cardsProv.updateNotes(card.id!, result);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isEmpty
              ? 'تم مسح ملاحظة الكرت'
              : 'تم حفظ ملاحظة الكرت بنجاح ✓',
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        backgroundColor: result.isEmpty ? null : AppColors.success,
      ),
    );
  }

  static void confirmDeleteCard(
    BuildContext context,
    CardsProvider prov,
    int cardId,
    String cardNum,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'تأكيد الحذف',
          style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
        ),
        content: Text(
          'هل تريد حذف الكرت رقم "$cardNum" من قاعدة البيانات نهائياً؟',
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              prov.deleteCard(cardId);
              Navigator.pop(ctx);
            },
            child: const Text('حذف', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
  }

  static void confirmDeleteSelected(BuildContext context, CardsProvider prov) {
    final count = prov.selectedCount;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'تأكيد حذف الكروت المحددة',
          style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
        ),
        content: Text(
          'هل تريد بالتأكيد حذف الكروت المحددة ($count كرت) نهائياً من قاعدة البيانات؟',
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              prov.deleteSelectedCards();
              Navigator.pop(ctx);
            },
            child: const Text('حذف المحدد', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
  }

  static void confirmClearAll(BuildContext context, CardsProvider prov) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'تأكيد مسح كافة الكروت المصطادة',
          style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'هل تريد بالتأكيد حذف كافة الكروت المصطادة نهائياً من قاعدة البيانات؟ لا يمكن التراجع عن هذا الإجراء.',
          style: TextStyle(fontFamily: 'Cairo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              prov.clearAllCards();
              Navigator.pop(ctx);
            },
            child: const Text('مسح الكل', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
  }

  static void confirmClearAllTested(BuildContext context, CardsProvider prov) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'تأكيد مسح سجل الكروت المختبرة',
          style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'هل تريد بالتأكيد مسح كافة سجلات الكروت التي تم فحصها واختبارها؟\n\nملاحظة: هذا الإجراء لن يحذف الكروت المصطادة بنجاح المحفوظة في التبويب الأول.',
          style: TextStyle(fontFamily: 'Cairo', fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              prov.clearAllTestedCards();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'تم مسح سجل الكروت المختبرة بنجاح 🗑️',
                    style: TextStyle(fontFamily: 'Cairo'),
                  ),
                ),
              );
            },
            child: const Text('مسح السجل', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
  }

  static Future<void> showExcelImportDialog(
    BuildContext context,
    CardsProvider cardsProv,
    SettingsProvider settingsProv,
  ) async {
    bool includeExampleRow = true;
    bool skipFirstRow = true;
    bool isSavingTemplate = false;

    final selectedSkipHeader = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final sampleUrl = settingsProv.settings.url.trim().isNotEmpty
              ? settingsProv.settings.url.trim()
              : 'http://a.com';

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            titlePadding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
            contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.table_chart_rounded,
                    color: AppColors.success,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'استيراد كروت من ملف Excel',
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
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(
                        alpha: isDark ? 0.16 : 0.07,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'يعتمد الاستيراد كلياً على ترتيب الأعمدة (من A إلى F) بغض النظر عن أسماء العناوين. العمود الأول (رقم الكرت) هو الوحيد الإلزامي.',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.5,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'محاكاة شكل وترتيب أعمدة جدول الاستيراد:',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Colors.grey.withValues(alpha: 0.35),
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowHeight: 38,
                        dataRowMinHeight: 34,
                        dataRowMaxHeight: 38,
                        columnSpacing: 14,
                        horizontalMargin: 10,
                        headingRowColor: WidgetStateProperty.all(
                          AppColors.primary.withValues(
                            alpha: isDark ? 0.3 : 0.14,
                          ),
                        ),
                        columns: const [
                          DataColumn(
                            label: Text(
                              'A • رقم الكرت *',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'B • الرابط',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'C • التاريخ',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'D • الوقت',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'E • مستخدم (0/1)',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'F • التوافر',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                        rows: [
                          DataRow(
                            cells: [
                              const DataCell(
                                Text(
                                  '1234567890',
                                  style: TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  sampleUrl,
                                  style: const TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                              const DataCell(
                                Text(
                                  '2026-12-07',
                                  style: TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                              const DataCell(
                                Text(
                                  '14:30:00',
                                  style: TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                              const DataCell(
                                Text(
                                  '0',
                                  style: TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              const DataCell(
                                Text(
                                  'متاح',
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 11,
                                    color: AppColors.success,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.04)
                        : Colors.grey.shade50,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: Colors.grey.withValues(alpha: 0.25),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CheckboxListTile(
                            value: includeExampleRow,
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: AppColors.primary,
                            title: const Text(
                              'إضافة صف بيانات تجريبي (Example) داخل القالب',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onChanged: (v) {
                              setDialogState(() {
                                includeExampleRow = v ?? true;
                              });
                            },
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: BorderSide(
                                color: AppColors.primary.withValues(alpha: 0.6),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                            ),
                            icon: isSavingTemplate
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.download_rounded,
                                    size: 18,
                                  ),
                            label: Text(
                              isSavingTemplate
                                  ? 'جاري حفظ القالب...'
                                  : 'تنزيل / حفظ قالب ملف Excel (.xlsx)',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onPressed: isSavingTemplate
                                ? null
                                : () async {
                                    setDialogState(
                                      () => isSavingTemplate = true,
                                    );
                                    final ok = await cardsProv
                                        .exportImportTemplateToExcel(
                                          includeExampleRow: includeExampleRow,
                                          defaultLoginUrl:
                                              settingsProv.settings.url,
                                        );
                                    if (!ctx.mounted) return;
                                    setDialogState(
                                      () => isSavingTemplate = false,
                                    );
                                    if (ok) {
                                      final res =
                                          cardsProv.lastExportResult ?? {};
                                      ExcelDialogs.showExportSuccessDialog(
                                        ctx,
                                        res,
                                        countLabel: 'عدد صفوف القالب:',
                                        countUnit: 'صف',
                                        shareTitlePrefix:
                                            'مشاركة قالب استيراد الكروت',
                                      );
                                    } else {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            '❌ تعذر حفظ قالب ملف الإكسل، تأكد من إذن الملفات',
                                            style: TextStyle(fontFamily: 'Cairo'),
                                          ),
                                          backgroundColor: AppColors.danger,
                                        ),
                                      );
                                    }
                                  },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: skipFirstRow,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.success,
                    title: const Text(
                      'تجاهل الصف الأول كصف عناوين عند الاستيراد',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: const Text(
                      'قم بإلغاء التحديد فقط إذا كان ملفك يبدأ بأرقام الكروت من الصف الأول مباشرة.',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 10.5,
                        color: Colors.grey,
                      ),
                    ),
                    onChanged: (v) {
                      setDialogState(() => skipFirstRow = v ?? true);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'إلغاء',
                  style: TextStyle(fontFamily: 'Cairo'),
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.folder_open_rounded, size: 18),
                label: const Text(
                  'اختيار ملف Excel للاستيراد',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onPressed: () => Navigator.pop(ctx, skipFirstRow),
              ),
            ],
          );
        },
      ),
    );

    if (selectedSkipHeader == null || !context.mounted) return;
    await _handleExcelImport(
      context,
      cardsProv,
      settingsProv,
      skipFirstRow: selectedSkipHeader,
    );
  }

  static Future<void> _handleExcelImport(
    BuildContext context,
    CardsProvider cardsProv,
    SettingsProvider settingsProv, {
    bool skipFirstRow = true,
  }) async {
    final pickRes = await NativeBridge.pickExcelFile();
    if (!context.mounted) return;

    if (pickRes['cancelled'] == true) return;
    if (pickRes['success'] != true || pickRes['bytes'] == null) {
      final err =
          pickRes['error']?.toString() ?? 'تعذر اختيار أو قراءة ملف الإكسل';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '❌ $err',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final rawBytes = pickRes['bytes'];
    final Uint8List bytes = rawBytes is Uint8List
        ? rawBytes
        : Uint8List.fromList(List<int>.from(rawBytes as List));
    final fileName = pickRes['fileName']?.toString() ?? 'Hunted_Cards.xlsx';

    final preview = cardsProv.previewExcelImport(
      bytes: bytes,
      fileName: fileName,
      defaultLoginUrl: settingsProv.settings.url,
      skipFirstRow: skipFirstRow,
    );

    if (preview.hasError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '⚠️ ${preview.errorMessage}',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final confirmed = await _showExcelImportPreviewDialog(context, preview);
    if (confirmed != true || !context.mounted) return;

    final result = await cardsProv.importParsedCards(preview.cardsToImport);
    if (!context.mounted) return;

    final inserted = result['inserted'] ?? 0;
    final totalSkippedDuplicates =
        preview.duplicateCount + (result['skippedDuplicates'] ?? 0);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          totalSkippedDuplicates > 0
              ? '✅ تم استيراد ($inserted) كرت بنجاح • تم تخطي ($totalSkippedDuplicates) مكرر'
              : '✅ تم استيراد ($inserted) كرت بنجاح من ملف الإكسل!',
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        backgroundColor: AppColors.success,
      ),
    );
  }

  static Future<bool?> _showExcelImportPreviewDialog(
    BuildContext context,
    ExcelImportPreview preview,
  ) {
    final sampleCards = preview.cardsToImport.take(5).toList();
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.upload_file_rounded,
                color: AppColors.success,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'معاينة استيراد الكروت (Excel)',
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
                '📄 الملف: ${preview.fileName}',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              _buildImportSummaryRow(
                'إجمالي الصفوف المقروءة',
                '${preview.totalDataRows}',
                AppColors.primary,
              ),
              _buildImportSummaryRow(
                'كروت جديدة قابلة للاستيراد',
                '${preview.newCardsCount}',
                AppColors.success,
              ),
              _buildImportSummaryRow(
                'كروت مكررة (سيتم تخطيها)',
                '${preview.duplicateCount}',
                AppColors.warning,
              ),
              if (preview.invalidRowCount > 0)
                _buildImportSummaryRow(
                  'صفوف غير صالحة / بدون رقم كرت',
                  '${preview.invalidRowCount}',
                  AppColors.danger,
                ),
              if (sampleCards.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'عينة من الكروت الجديدة:',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final c in sampleCards)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            '• ${c.cardNumber}  (${c.isUsed ? 'مستخدم' : 'غير مستخدم'} • ${c.isAvailable ? 'متاح' : 'غير متاح'})',
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      if (preview.newCardsCount > sampleCards.length)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '... و (${preview.newCardsCount - sampleCards.length}) كرت إضافي',
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ] else ...[
                const SizedBox(height: 10),
                const Text(
                  'جميع الكروت في هذا الملف موجودة مسبقاً ولا توجد كروت جديدة لاستيرادها.',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    color: AppColors.warning,
                  ),
                ),
              ],
            ],
          ),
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
            label: Text(
              'تأكيد الاستيراد (${preview.newCardsCount})',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.bold,
              ),
            ),
            onPressed: preview.newCardsCount > 0
                ? () => Navigator.pop(ctx, true)
                : null,
          ),
        ],
      ),
    );
  }

  static Widget _buildImportSummaryRow(
    String label,
    String value,
    Color color,
  ) {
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

  static Future<void> handleExcelExport(
    BuildContext context,
    CardsProvider cardsProv,
  ) async {
    if (cardsProv.selectedCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '⚠️ يرجى تحديد كروت من القائمة أولاً لتصديرها',
            style: TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final shouldProceed = await ExcelDialogs.ensureStoragePermission(context);
    if (!shouldProceed || !context.mounted) return;

    final ok = await cardsProv.exportCardsToExcel();
    if (!context.mounted) return;

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '❌ تعذر تصدير ملف الإكسل، يرجى التأكد من منح إذن الملفات',
            style: TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final res = cardsProv.lastExportResult ?? {};
    ExcelDialogs.showExportSuccessDialog(
      context,
      res,
      countLabel: 'عدد الكروت المصدرة:',
      countUnit: 'كرت',
      shareTitlePrefix: 'مشاركة كروت الشبكة المصطادة',
    );
  }
}

class _EditCardNotesDialog extends StatefulWidget {
  final String cardNumber;
  final String initialNotes;

  const _EditCardNotesDialog({
    required this.cardNumber,
    required this.initialNotes,
  });

  @override
  State<_EditCardNotesDialog> createState() => _EditCardNotesDialogState();
}

class _EditCardNotesDialogState extends State<_EditCardNotesDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNotes);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.edit_note_rounded, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'ملاحظات الكرت: ${widget.cardNumber}',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: TextField(
        controller: _controller,
        maxLines: 4,
        minLines: 2,
        autofocus: true,
        decoration: InputDecoration(
          hintText: 'اكتب ملاحظتك حول هذا الكرت...',
          hintStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
      ),
      actions: [
        if (widget.initialNotes.isNotEmpty)
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text(
              'مسح الملاحظة',
              style: TextStyle(
                fontFamily: 'Cairo',
                color: AppColors.danger,
              ),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('حفظ', style: TextStyle(fontFamily: 'Cairo')),
        ),
      ],
    );
  }
}
