import 'package:flutter/material.dart';
import 'package:networking/core/constants/app_colors.dart';
import 'package:networking/data/models/tested_card_model.dart';
import 'package:networking/presentation/providers/cards_provider.dart';
import 'package:networking/presentation/screens/cards/cards_dialogs.dart';

/// التبويب الثاني: سجل الكروت المختبرة (PaginatedDataTable)
class TestedCardsView extends StatefulWidget {
  final CardsProvider cardsProv;

  const TestedCardsView({super.key, required this.cardsProv});

  @override
  State<TestedCardsView> createState() => _TestedCardsViewState();
}

class _TestedCardsViewState extends State<TestedCardsView> {
  int _rowsPerPage = 25;
  final TextEditingController _testedSearchCtrl = TextEditingController();

  @override
  void dispose() {
    _testedSearchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cardsProv = widget.cardsProv;
    final testedCards = cardsProv.testedCards;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: Theme.of(context).cardColor,
          child: Column(
            children: [
              TextField(
                controller: _testedSearchCtrl,
                onChanged: (q) => cardsProv.setTestedSearchQuery(q),
                decoration: InputDecoration(
                  hintText: 'البحث في الكروت المختبرة أو رسائل الرد...',
                  hintStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _testedSearchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _testedSearchCtrl.clear();
                            cardsProv.setTestedSearchQuery('');
                          },
                        )
                      : null,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  filled: true,
                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Chip(
                    avatar: const Icon(Icons.list_alt, size: 16),
                    label: Text(
                      'إجمالي المختبر: ${cardsProv.totalTestedCount}',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    backgroundColor:
                        Theme.of(context).brightness == Brightness.dark
                            ? AppColors.primary.withValues(alpha: 0.18)
                            : AppColors.primaryLight,
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                    ),
                    icon: const Icon(Icons.delete_sweep, size: 18),
                    label: const Text(
                      'مسح سجل المختبر',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: () =>
                        CardsDialogs.confirmClearAllTested(context, cardsProv),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: cardsProv.isLoadingTested
              ? const Center(child: CircularProgressIndicator())
              : testedCards.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.history_toggle_off_outlined,
                              size: 60,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'سجل الكروت المختبرة فارغ حتى الآن',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 36),
                      child: PaginatedDataTable(
                        header: const Text(
                          'سجل الفحص والاختبار الشامل',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        rowsPerPage: _rowsPerPage,
                        availableRowsPerPage: const [25, 50, 100],
                        onRowsPerPageChanged: (val) {
                          if (val != null) {
                            setState(() => _rowsPerPage = val);
                          }
                        },
                        showCheckboxColumn: false,
                        columns: const [
                          DataColumn(
                            label: Text(
                              'رقم الكرت',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'وقت وتاريخ الفحص',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'النتيجة',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'رسالة صفحة الدخول / البوابة',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                        source: TestedCardsTableSource(context, testedCards),
                      ),
                    ),
        ),
      ],
    );
  }
}

class TestedCardsTableSource extends DataTableSource {
  final BuildContext context;
  final List<TestedCardModel> items;

  TestedCardsTableSource(this.context, this.items);

  @override
  DataRow? getRow(int index) {
    if (index >= items.length) return null;
    final item = items[index];
    final isSuccess = item.status == 'success';
    final isLast = item.isLastTested;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color rowBgColor;
    if (isLast) {
      rowBgColor = isDark
          ? AppColors.primary.withValues(alpha: 0.28)
          : AppColors.primaryLight.withValues(alpha: 0.75);
    } else if (isSuccess) {
      rowBgColor = isDark
          ? AppColors.success.withValues(alpha: 0.15)
          : AppColors.successLight.withValues(alpha: 0.6);
    } else {
      rowBgColor = isDark
          ? AppColors.danger.withValues(alpha: 0.12)
          : AppColors.dangerLight.withValues(alpha: 0.5);
    }

    return DataRow.byIndex(
      index: index,
      color: WidgetStateProperty.all(rowBgColor),
      cells: [
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SelectableText(
                item.cardNumber,
                style: TextStyle(
                  fontFamily: 'Consolas',
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isLast
                      ? AppColors.primary
                      : (isSuccess ? AppColors.success : AppColors.danger),
                ),
              ),
              if (isLast) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '🎯 آخر مفحوص',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        DataCell(
          Text(
            item.testedAt,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              color: Colors.grey,
            ),
          ),
        ),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isSuccess
                  ? (isDark
                      ? AppColors.success.withValues(alpha: 0.25)
                      : AppColors.successLight)
                  : (isDark
                      ? AppColors.danger.withValues(alpha: 0.25)
                      : AppColors.dangerLight),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              isSuccess ? '✅ ناجح' : '❌ فاشل',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isSuccess ? AppColors.success : AppColors.danger,
              ),
            ),
          ),
        ),
        DataCell(
          Tooltip(
            message: item.portalMessage,
            child: SizedBox(
              width: 180,
              child: Text(
                item.portalMessage.isEmpty ? '-' : item.portalMessage,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11,
                  color: isDark ? Colors.grey.shade300 : Colors.black87,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => items.length;

  @override
  int get selectedRowCount => 0;
}
