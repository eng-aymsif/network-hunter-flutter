import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:networking/core/constants/app_colors.dart';
import 'package:networking/core/utils/native_bridge.dart';
import 'package:networking/data/models/card_model.dart';
import 'package:networking/presentation/providers/cards_provider.dart';
import 'package:networking/presentation/providers/engine_provider.dart';
import 'package:networking/presentation/providers/logs_provider.dart';
import 'package:networking/presentation/providers/settings_provider.dart';
import 'package:networking/presentation/screens/cards/cards_dialogs.dart';

/// التبويب الأول: الكروت المصطادة بنجاح (التخطيط المدمج الذكي + الفلاتر + شريط العمليات السياقي)
class HuntedCardsView extends StatefulWidget {
  final CardsProvider cardsProv;
  final SettingsProvider settingsProv;

  const HuntedCardsView({
    super.key,
    required this.cardsProv,
    required this.settingsProv,
  });

  @override
  State<HuntedCardsView> createState() => _HuntedCardsViewState();
}

class _HuntedCardsViewState extends State<HuntedCardsView> {
  final TextEditingController _huntedSearchCtrl = TextEditingController();
  final ScrollController _cardsScrollController = ScrollController();
  final Map<int, GlobalKey> _cardItemKeys = {};
  int? _lastAutoScrolledCardId;

  @override
  void dispose() {
    _huntedSearchCtrl.dispose();
    _cardsScrollController.dispose();
    super.dispose();
  }

  void _scheduleAutoScrollToCheckingCard(
    List<CardModel> cards,
    int? checkingCardId,
    bool isMultiColumn,
    double maxWidth,
  ) {
    if (checkingCardId == null) {
      _lastAutoScrolledCardId = null;
      return;
    }
    if (_lastAutoScrolledCardId == checkingCardId) return;
    _lastAutoScrolledCardId = checkingCardId;

    final targetIndex = cards.indexWhere((c) => c.id == checkingCardId);
    if (targetIndex < 0) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final itemCtx = _cardItemKeys[checkingCardId]?.currentContext;
      if (itemCtx != null) {
        Scrollable.ensureVisible(
          itemCtx,
          alignment: 0.4,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOut,
        );
        return;
      }

      if (!_cardsScrollController.hasClients) return;
      final position = _cardsScrollController.position;
      double estimatedOffset;
      if (isMultiColumn) {
        final crossAxisCount = (maxWidth / 540).ceil().clamp(2, 6);
        final rowIndex = targetIndex ~/ crossAxisCount;
        estimatedOffset = rowIndex * 132.0 - (position.viewportDimension * 0.35);
      } else {
        estimatedOffset =
            targetIndex * 116.0 - (position.viewportDimension * 0.35);
      }
      final clamped = estimatedOffset.clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      _cardsScrollController
          .animateTo(
            clamped,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeInOut,
          )
          .then((_) {
        if (!mounted) return;
        final builtCtx = _cardItemKeys[checkingCardId]?.currentContext;
        if (builtCtx != null && builtCtx.mounted) {
          Scrollable.ensureVisible(
            builtCtx,
            alignment: 0.4,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final cardsProv = widget.cardsProv;
    final settingsProv = widget.settingsProv;
    final cards = cardsProv.cards;
    final isSelectionMode = cardsProv.isSelectionMode;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // 1. التخطيط المدمج الذكي: شريط البحث والأدوات + فلاتر تفاعلية بالعدادات
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          color: Theme.of(context).cardColor,
          child: Column(
            children: [
              if (!isSelectionMode)
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _huntedSearchCtrl,
                        onChanged: (q) => cardsProv.setSearchQuery(q),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'البحث عن رقم كرت...',
                          hintStyle: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12.5,
                          ),
                          prefixIcon: const Icon(Icons.search, size: 20),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 38,
                            minHeight: 36,
                          ),
                          suffixIcon: cardsProv.searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _huntedSearchCtrl.clear();
                                    cardsProv.setSearchQuery('');
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          filled: true,
                          fillColor: Theme.of(context).scaffoldBackgroundColor,
                        ),
                      ),
                    ),
                    if (settingsProv.settings.enableExcelImportExport) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'استيراد كروت من ملف Excel (.xlsx)',
                        icon: const Icon(
                          Icons.file_upload_rounded,
                          color: AppColors.success,
                        ),
                        onPressed: () => CardsDialogs.showExcelImportDialog(
                          context,
                          cardsProv,
                          settingsProv,
                        ),
                      ),
                    ],
                    PopupMenuButton<String>(
                      tooltip: 'أدوات القائمة',
                      icon: const Icon(Icons.more_vert_rounded),
                      onSelected: (value) async {
                        switch (value) {
                          case 'select_all':
                            cardsProv.selectAll();
                          case 'select_unused':
                            cardsProv.selectUnused();
                          case 'logout_purge':
                            await _handleManualLogoutAndPurge(context);
                          case 'clear_all':
                            CardsDialogs.confirmClearAll(context, cardsProv);
                        }
                      },
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(
                          value: 'select_all',
                          child: Row(
                            children: [
                              Icon(Icons.select_all, size: 18),
                              SizedBox(width: 8),
                              Text(
                                'تحديد الكل (المعروض حالياً)',
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'select_unused',
                          child: Row(
                            children: [
                              Icon(Icons.filter_alt_outlined, size: 18),
                              SizedBox(width: 8),
                              Text(
                                'تحديد الكروت غير المستخدمة',
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem(
                          value: 'logout_purge',
                          enabled: !cardsProv.isLoggingOut,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.logout_rounded,
                                size: 18,
                                color: AppColors.danger,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                cardsProv.isLoggingOut
                                    ? 'جاري تسجيل الخروج...'
                                    : 'تسجيل الخروج ومسح الكوكيز والكاش',
                                style: const TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 12.5,
                                  color: AppColors.danger,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'clear_all',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_sweep,
                                size: 18,
                                color: AppColors.danger,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'مسح كافة الكروت المصطادة',
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 12.5,
                                  color: AppColors.danger,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              else
                _buildSelectionActionBar(
                  context,
                  cardsProv,
                  settingsProv,
                  isDark,
                ),
              const SizedBox(height: 6),
              _buildLiveWifiBar(context, cardsProv, settingsProv, isDark),
              const SizedBox(height: 6),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _buildFilterChip(
                      context: context,
                      label: 'الكل',
                      count: cardsProv.totalCount,
                      selected: cardsProv.activeFilter == CardFilterType.all,
                      color: AppColors.primary,
                      onSelected: () => cardsProv.setFilter(CardFilterType.all),
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      context: context,
                      label: 'متاح',
                      count: cardsProv.availableCount,
                      selected:
                          cardsProv.activeFilter == CardFilterType.available,
                      color: AppColors.success,
                      onSelected: () =>
                          cardsProv.setFilter(CardFilterType.available),
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      context: context,
                      label: 'غير متاح',
                      count: cardsProv.unavailableCount,
                      selected:
                          cardsProv.activeFilter == CardFilterType.unavailable,
                      color: AppColors.danger,
                      onSelected: () =>
                          cardsProv.setFilter(CardFilterType.unavailable),
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      context: context,
                      label: 'غير مفحوص',
                      count: cardsProv.uncheckedCount,
                      selected:
                          cardsProv.activeFilter == CardFilterType.unchecked,
                      color: Colors.blueGrey,
                      onSelected: () =>
                          cardsProv.setFilter(CardFilterType.unchecked),
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      context: context,
                      label: 'غير مستخدم',
                      count: cardsProv.unusedCount,
                      selected: cardsProv.activeFilter == CardFilterType.unused,
                      color: AppColors.accent,
                      onSelected: () =>
                          cardsProv.setFilter(CardFilterType.unused),
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      context: context,
                      label: 'مستخدم',
                      count: cardsProv.usedCount,
                      selected: cardsProv.activeFilter == CardFilterType.used,
                      color: AppColors.purple,
                      onSelected: () =>
                          cardsProv.setFilter(CardFilterType.used),
                    ),
                  ],
                ),
              ),
              if (cardsProv.isCheckingBatch) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.primary.withValues(alpha: 0.16)
                        : AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              cardsProv.batchCheckStatus,
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: () =>
                                cardsProv.stopBatchAvailabilityCheck(),
                            icon: const Icon(
                              Icons.stop_circle_outlined,
                              size: 16,
                              color: AppColors.danger,
                            ),
                            label: Text(
                              cardsProv.isStoppingBatch
                                  ? 'فرض الإيقاف'
                                  : 'إيقاف',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.danger,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(value: cardsProv.batchProgress),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),

        // 2. قائمة الكروت المصطادة
        Expanded(
          child: cardsProv.isLoading
              ? const Center(child: CircularProgressIndicator())
              : cards.isEmpty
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
                              Icons.inventory_2_outlined,
                              size: 60,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'لا توجد كروت مصطادة حتى الآن',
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
                  : LayoutBuilder(
                      builder: (context, listConstraints) {
                        final isMultiColumn = listConstraints.maxWidth >= 760;
                        _scheduleAutoScrollToCheckingCard(
                          cards,
                          cardsProv.currentlyCheckingCardId,
                          isMultiColumn,
                          listConstraints.maxWidth,
                        );

                        Widget buildCardItem(BuildContext context, int index) {
                          final card = cards[index];
                          final isSelected =
                              cardsProv.selectedIds.contains(card.id);
                          final checkState =
                              cardsProv.getCardCheckState(card.id);
                          final isCurrentlyChecking =
                              checkState == CardAvailabilityCheckState.checking;
                          final itemKey = card.id != null
                              ? _cardItemKeys.putIfAbsent(
                                  card.id!,
                                  () => GlobalKey(),
                                )
                              : null;

                          return Card(
                            key: itemKey,
                            elevation: isCurrentlyChecking
                                ? 4
                                : (isSelected ? 3 : 1),
                            color: isCurrentlyChecking
                                ? (isDark
                                    ? AppColors.primary.withValues(alpha: 0.16)
                                    : AppColors.primary.withValues(alpha: 0.06))
                                : null,
                            margin: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: isCurrentlyChecking
                                    ? AppColors.primary
                                    : (isSelected
                                        ? AppColors.primary
                                        : Colors.transparent),
                                width: isCurrentlyChecking ? 2.0 : 1.5,
                              ),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                if (isSelectionMode && card.id != null) {
                                  cardsProv.toggleSelectCard(card.id!);
                                } else {
                                  CardsDialogs.showCardOptionsSheet(
                                    context,
                                    card,
                                    cardsProv,
                                    settingsProv,
                                  );
                                }
                              },
                              onLongPress: () {
                                if (card.id != null) {
                                  cardsProv.toggleSelectCard(card.id!);
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Row(
                                            children: [
                                              if (isSelectionMode)
                                                Padding(
                                                  padding:
                                                      const EdgeInsetsDirectional
                                                          .only(end: 4),
                                                  child: Checkbox(
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                    materialTapTargetSize:
                                                        MaterialTapTargetSize
                                                            .shrinkWrap,
                                                    value: isSelected,
                                                    onChanged: (_) {
                                                      if (card.id != null) {
                                                        cardsProv
                                                            .toggleSelectCard(
                                                              card.id!,
                                                            );
                                                      }
                                                    },
                                                  ),
                                                ),
                                              Icon(
                                                card.isUsed
                                                    ? Icons.check_circle
                                                    : Icons
                                                        .radio_button_unchecked,
                                                color: card.isUsed
                                                    ? Colors.grey
                                                    : AppColors.success,
                                                size: 20,
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  card.cardNumber,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontFamily: 'Consolas',
                                                    fontSize: 17,
                                                    fontWeight: FontWeight.bold,
                                                    color: card.isUsed
                                                        ? Colors.grey
                                                        : AppColors.primary,
                                                    decoration: card.isUsed
                                                        ? TextDecoration
                                                            .lineThrough
                                                        : null,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Wrap(
                                          spacing: 4,
                                          runSpacing: 4,
                                          children: [
                                            _buildAvailabilityBadge(
                                              context,
                                              card.isAvailable,
                                              checkState: checkState,
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: card.isUsed
                                                    ? Colors.grey.shade200
                                                    : AppColors.successLight,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                card.isUsed
                                                    ? '✅ مستخدم'
                                                    : '⭕ غير مستخدم',
                                                style: TextStyle(
                                                  fontFamily: 'Cairo',
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: card.isUsed
                                                      ? Colors.grey.shade700
                                                      : AppColors.success,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    if (card.wifiName.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      _buildWifiBadge(
                                        context,
                                        card.wifiName,
                                        cardsProv.currentWifiSsid,
                                      ),
                                    ],
                                    if (card.autoNotes.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? AppColors.primary
                                                  .withValues(alpha: 0.16)
                                              : Colors.blueGrey
                                                  .withValues(alpha: 0.08),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: AppColors.primary
                                                .withValues(alpha: 0.2),
                                            width: 0.7,
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Padding(
                                              padding: EdgeInsets.only(top: 2),
                                              child: Icon(
                                                Icons.info_outline_rounded,
                                                size: 13.5,
                                                color: AppColors.accent,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                card.autoNotes,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'Cairo',
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: isDark
                                                      ? Colors.grey.shade200
                                                      : Colors.blueGrey.shade800,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    if (settingsProv.settings.enableCardNotes &&
                                        card.notes.isNotEmpty) ...[
                                      const SizedBox(height: 5),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? AppColors.accent
                                                  .withValues(alpha: 0.14)
                                              : AppColors.primaryLight
                                                  .withValues(alpha: 0.55),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Padding(
                                              padding: EdgeInsets.only(top: 2),
                                              child: Icon(
                                                Icons.sticky_note_2_outlined,
                                                size: 14,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                card.notes,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'Cairo',
                                                  fontSize: 11.5,
                                                  color: isDark
                                                      ? Colors.grey.shade200
                                                      : Colors.black87,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'التاريخ: ${card.foundAt}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontFamily: 'Cairo',
                                              fontSize: 11,
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: 'تبديل حالة الاستخدام',
                                              icon: Icon(
                                                card.isUsed
                                                    ? Icons.undo
                                                    : Icons.check,
                                                size: 18,
                                                color: AppColors.primary,
                                              ),
                                              onPressed: () {
                                                if (card.id != null) {
                                                  cardsProv
                                                      .toggleUsed(card.id!);
                                                }
                                              },
                                            ),
                                            IconButton(
                                              tooltip: 'نسخ الرقم',
                                              icon: const Icon(
                                                Icons.copy,
                                                size: 18,
                                                color: AppColors.accent,
                                              ),
                                              onPressed: () {
                                                cardsProv.copyCardNumber(
                                                  card.cardNumber,
                                                );
                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      'تم نسخ الرقم: ${card.cardNumber}',
                                                      style: const TextStyle(
                                                        fontFamily: 'Cairo',
                                                      ),
                                                    ),
                                                    duration: const Duration(
                                                      seconds: 1,
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                            IconButton(
                                              tooltip: 'حذف',
                                              icon: const Icon(
                                                Icons.delete_outline,
                                                size: 18,
                                                color: AppColors.danger,
                                              ),
                                              onPressed: () {
                                                if (card.id != null) {
                                                  CardsDialogs.confirmDeleteCard(
                                                    context,
                                                    cardsProv,
                                                    card.id!,
                                                    card.cardNumber,
                                                  );
                                                }
                                              },
                                            ),
                                            IconButton(
                                              tooltip: 'المزيد من الإجراءات',
                                              icon: const Icon(
                                                Icons.more_vert_rounded,
                                                size: 18,
                                                color: AppColors.primary,
                                              ),
                                              onPressed: () {
                                                CardsDialogs
                                                    .showCardOptionsSheet(
                                                  context,
                                                  card,
                                                  cardsProv,
                                                  settingsProv,
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        if (isMultiColumn) {
                          return GridView.builder(
                            controller: _cardsScrollController,
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 32),
                            gridDelegate:
                                SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 540,
                                  mainAxisExtent:
                                      settingsProv.settings.enableCardNotes
                                          ? 182
                                          : 148,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 10,
                                ),
                            itemCount: cards.length,
                            itemBuilder: buildCardItem,
                          );
                        }

                        return ListView.separated(
                          controller: _cardsScrollController,
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
                          itemCount: cards.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 8),
                          itemBuilder: buildCardItem,
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildFilterChip({
    required BuildContext context,
    required String label,
    required int count,
    required bool selected,
    required Color color,
    required VoidCallback onSelected,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return FilterChip(
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      selectedColor: color.withValues(alpha: isDark ? 0.28 : 0.16),
      backgroundColor: isDark
          ? Colors.white.withValues(alpha: 0.05)
          : Colors.grey.shade100,
      side: BorderSide(
        color: selected ? color : Colors.grey.withValues(alpha: 0.25),
        width: selected ? 1.3 : 0.8,
      ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              fontWeight: selected ? FontWeight.bold : FontWeight.w600,
              color: selected ? color : null,
            ),
          ),
          const SizedBox(width: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: selected
                  ? color
                  : color.withValues(alpha: isDark ? 0.22 : 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: selected ? Colors.white : color,
              ),
            ),
          ),
        ],
      ),
      onSelected: (_) => onSelected(),
    );
  }

  Widget _buildSelectionActionBar(
    BuildContext context,
    CardsProvider cardsProv,
    SettingsProvider settingsProv,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.primary.withValues(alpha: 0.16)
            : AppColors.primaryLight.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                tooltip: 'إلغاء التحديد',
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () => cardsProv.clearSelection(),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'تم تحديد (${cardsProv.selectedCount}) كرت',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.select_all_rounded, size: 16),
                label: const Text(
                  'تحديد الكل',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onPressed: () => cardsProv.selectAll(),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.wifi_tethering, size: 15),
                  label: const Text(
                    'فحص التوافر',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: cardsProv.isCheckingBatch
                      ? null
                      : () async {
                          final engineProv = context.read<EngineProvider>();
                          if (engineProv.isRunning) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  '⚠️ يرجى إيقاف المحرك أولاً قبل تشغيل فحص توافر الكروت',
                                  style: TextStyle(fontFamily: 'Cairo'),
                                ),
                                backgroundColor: AppColors.warning,
                              ),
                            );
                            return;
                          }
                          final logsProv = context.read<LogsProvider>();
                          final selected = cardsProv.cards
                              .where(
                                (c) => cardsProv.selectedIds.contains(c.id),
                              )
                              .toList();
                          if (selected.isEmpty) return;
                          final summary =
                              await cardsProv.checkBatchAvailability(
                            selected,
                            settingsProv.settings,
                            onLog: (m) => logsProv.addLog(m),
                          );
                          if (!context.mounted || summary.items.isEmpty) return;
                          await CardsDialogs.showAvailabilitySummaryDialog(
                            context,
                            summary,
                            cardsProv,
                            settingsProv,
                          );
                        },
                ),
                const SizedBox(width: 6),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: const Icon(
                    Icons.wifi_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  label: const Text(
                    'تغيير الشبكة',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  onPressed: () => CardsDialogs.showAssignWifiNetworkDialog(
                    context,
                    cardsProv,
                  ),
                ),
                const SizedBox(width: 6),
                if (settingsProv.settings.enableExcelImportExport) ...[
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    avatar: const Icon(
                      Icons.file_download_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    label: const Text(
                      'تصدير Excel',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    onPressed: () =>
                        CardsDialogs.handleExcelExport(context, cardsProv),
                  ),
                  const SizedBox(width: 6),
                ],
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: const Icon(
                    Icons.check_circle_outline,
                    size: 16,
                    color: AppColors.purple,
                  ),
                  label: const Text(
                    'كمستخدم',
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 11),
                  ),
                  onPressed: () async {
                    final count = cardsProv.selectedCount;
                    await cardsProv.setSelectedUsedStatus(true);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '✅ تم تعيين ($count) كرت كـ مستخدم',
                          style: const TextStyle(fontFamily: 'Cairo'),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 6),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: const Icon(
                    Icons.undo_rounded,
                    size: 16,
                    color: AppColors.success,
                  ),
                  label: const Text(
                    'كغير مستخدم',
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 11),
                  ),
                  onPressed: () async {
                    final count = cardsProv.selectedCount;
                    await cardsProv.setSelectedUsedStatus(false);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '✅ تم تعيين ($count) كرت كـ غير مستخدم',
                          style: const TextStyle(fontFamily: 'Cairo'),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 6),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: const Icon(
                    Icons.copy_all_rounded,
                    size: 16,
                    color: AppColors.accent,
                  ),
                  label: const Text(
                    'نسخ الأرقام',
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 11),
                  ),
                  onPressed: () async {
                    final copied = await cardsProv.copySelectedCardNumbers();
                    if (!context.mounted || copied == 0) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '📋 تم نسخ ($copied) رقم كرت إلى الحافظة',
                          style: const TextStyle(fontFamily: 'Cairo'),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 6),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: const Icon(
                    Icons.share_rounded,
                    size: 16,
                    color: AppColors.accent,
                  ),
                  label: const Text(
                    'مشاركة',
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 11),
                  ),
                  onPressed: () => cardsProv.shareFormattedCards(),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: const Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: AppColors.danger,
                  ),
                  label: const Text(
                    'حذف',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.danger,
                    ),
                  ),
                  side: BorderSide(
                    color: AppColors.danger.withValues(alpha: 0.4),
                  ),
                  onPressed: () =>
                      CardsDialogs.confirmDeleteSelected(context, cardsProv),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleManualLogoutAndPurge(BuildContext context) async {
    final engineProv = context.read<EngineProvider>();
    final ok = await engineProv.manualLogoutAndPurge();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '✅ تم تسجيل الخروج من الكرت المتصل ومسح الكاش والكوكيز بالكامل!'
              : '⚠️ تعذر إتمام بعض خطوات تسجيل الخروج',
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        backgroundColor: ok ? AppColors.success : AppColors.warning,
      ),
    );
  }

  Widget _buildLiveWifiBar(
    BuildContext context,
    CardsProvider cardsProv,
    SettingsProvider settingsProv,
    bool isDark,
  ) {
    final wifiInfo = cardsProv.wifiConnectionInfo;
    final currentWifi = cardsProv.currentWifiSsid.trim();
    final distinctWifis = cardsProv.distinctCardWifiNames;
    final hasCurrentWifi = currentWifi.isNotEmpty;
    final currentCount = cardsProv.currentWifiCardsCount;

    final String barText;
    final IconData barIcon;
    final Color barColor;
    if (hasCurrentWifi) {
      barText = 'الشبكة الحالية: $currentWifi';
      barIcon = Icons.wifi_rounded;
      barColor = AppColors.success;
    } else if (wifiInfo.needsLocationPermission) {
      barText = 'متصل بالواي فاي — امنح إذن الموقع لقراءة اسم الشبكة';
      barIcon = Icons.location_disabled_rounded;
      barColor = AppColors.warning;
    } else if (wifiInfo.needsLocationEnabled) {
      barText = 'متصل بالواي فاي — فعّل الموقع (GPS) لقراءة اسم الشبكة';
      barIcon = Icons.gps_off_rounded;
      barColor = AppColors.warning;
    } else if (wifiInfo.isWifiConnected) {
      barText = 'متصل بالواي فاي — اضغط لتحديث اسم الشبكة';
      barIcon = Icons.wifi_rounded;
      barColor = AppColors.primary;
    } else {
      barText = 'غير متصل بشبكة واي فاي (اضغط للتحديث)';
      barIcon = Icons.wifi_off_rounded;
      barColor = AppColors.warning;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : barColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: barColor.withValues(alpha: 0.3),
          width: 0.9,
        ),
      ),
      child: Row(
        children: [
          Icon(barIcon, size: 16, color: barColor),
          const SizedBox(width: 6),
          Expanded(
            child: InkWell(
              onTap: () => cardsProv.refreshCurrentWifiSsid(),
              child: Text(
                barText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: barColor,
                ),
              ),
            ),
          ),
          if (wifiInfo.needsLocationPermission) ...[
            const SizedBox(width: 4),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () async {
                await NativeBridge.requestAppPermissions();
                await Future.delayed(const Duration(milliseconds: 500));
                await cardsProv.refreshCurrentWifiSsid();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.warning,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'منح الإذن',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ] else if (wifiInfo.needsLocationEnabled) ...[
            const SizedBox(width: 4),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () async {
                await NativeBridge.openLocationSettings();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.warning,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'تفعيل GPS',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
          if (hasCurrentWifi) ...[
            const SizedBox(width: 4),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => cardsProv.toggleOnlyCurrentWifi(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: cardsProv.onlyCurrentWifi
                      ? AppColors.primary
                      : AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'الحالية فقط ($currentCount)',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: cardsProv.onlyCurrentWifi
                        ? Colors.white
                        : AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
          if (distinctWifis.isNotEmpty) ...[
            const SizedBox(width: 4),
            PopupMenuButton<String>(
              tooltip: 'فلترة حسب اسم الشبكة',
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.filter_list_rounded,
                size: 18,
                color: cardsProv.selectedWifiFilter != null
                    ? AppColors.primary
                    : Colors.grey,
              ),
              onSelected: (val) {
                cardsProv.setWifiFilter(val == '__ALL__' ? null : val);
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: '__ALL__',
                  child: Row(
                    children: [
                      Icon(
                        cardsProv.selectedWifiFilter == null &&
                                !cardsProv.onlyCurrentWifi
                            ? Icons.check
                            : Icons.wifi,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'جميع الشبكات',
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                for (final w in distinctWifis)
                  PopupMenuItem(
                    value: w,
                    child: Row(
                      children: [
                        Icon(
                          cardsProv.selectedWifiFilter == w
                              ? Icons.check
                              : Icons.wifi_rounded,
                          size: 16,
                          color: hasCurrentWifi &&
                                  w.toLowerCase() == currentWifi.toLowerCase()
                              ? AppColors.success
                              : AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            w,
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (hasCurrentWifi && currentCount > 0 && !cardsProv.isCheckingBatch)
            IconButton(
              tooltip: 'فحص توافر كروت الشبكة الحالية فقط',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: const Icon(
                Icons.wifi_tethering,
                size: 17,
                color: AppColors.primary,
              ),
              onPressed: () async {
                final engineProv = context.read<EngineProvider>();
                if (engineProv.isRunning) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        '⚠️ يرجى إيقاف المحرك أولاً قبل تشغيل فحص توافر الكروت',
                        style: TextStyle(fontFamily: 'Cairo'),
                      ),
                      backgroundColor: AppColors.warning,
                    ),
                  );
                  return;
                }
                final logsProv = context.read<LogsProvider>();
                final curLower = currentWifi.toLowerCase();
                final matching = cardsProv.cards
                    .where((c) => c.wifiName.trim().toLowerCase() == curLower)
                    .toList();
                if (matching.isEmpty) return;
                final summary = await cardsProv.checkBatchAvailability(
                  matching,
                  settingsProv.settings,
                  onLog: (m) => logsProv.addLog(m),
                );
                if (!context.mounted || summary.items.isEmpty) return;
                await CardsDialogs.showAvailabilitySummaryDialog(
                  context,
                  summary,
                  cardsProv,
                  settingsProv,
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildWifiBadge(
    BuildContext context,
    String cardWifi,
    String currentWifi,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final matchesCurrent = currentWifi.trim().isNotEmpty &&
        cardWifi.trim().toLowerCase() == currentWifi.trim().toLowerCase();
    final color = matchesCurrent ? AppColors.success : AppColors.warning;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.16 : 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withValues(alpha: 0.28),
          width: 0.7,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              matchesCurrent ? Icons.wifi_rounded : Icons.wifi_off_rounded,
              size: 14,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'الشبكة: $cardWifi',
              softWrap: true,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvailabilityBadge(
    BuildContext context,
    bool? isAvailable, {
    CardAvailabilityCheckState? checkState,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color bg;
    Color fg;
    Widget leading;
    String label;

    switch (checkState) {
      case CardAvailabilityCheckState.checking:
        bg = isDark
            ? AppColors.primary.withValues(alpha: 0.22)
            : AppColors.primaryLight;
        fg = AppColors.primary;
        leading = const SizedBox(
          width: 12,
          height: 12,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.primary,
          ),
        );
        label = 'جاري الفحص...';
      case CardAvailabilityCheckState.pending:
        bg = isDark
            ? AppColors.warning.withValues(alpha: 0.2)
            : AppColors.warning.withValues(alpha: 0.12);
        fg = AppColors.warning;
        leading = const Icon(
          Icons.schedule_rounded,
          size: 14,
          color: AppColors.warning,
        );
        label = 'في الانتظار';
      case CardAvailabilityCheckState.available:
        bg = isDark
            ? AppColors.success.withValues(alpha: 0.2)
            : AppColors.successLight;
        fg = AppColors.success;
        leading = const Icon(
          Icons.check_circle_rounded,
          size: 14,
          color: AppColors.success,
        );
        label = 'متاح';
      case CardAvailabilityCheckState.unavailable:
        bg = isDark
            ? AppColors.danger.withValues(alpha: 0.2)
            : AppColors.dangerLight;
        fg = AppColors.danger;
        leading = const Icon(
          Icons.cancel_rounded,
          size: 14,
          color: AppColors.danger,
        );
        label = 'غير متاح';
      case null:
        if (isAvailable == true) {
          bg = isDark
              ? AppColors.success.withValues(alpha: 0.2)
              : AppColors.successLight;
          fg = AppColors.success;
          leading = const Icon(
            Icons.check_circle_rounded,
            size: 14,
            color: AppColors.success,
          );
          label = 'متاح';
        } else if (isAvailable == false) {
          bg = isDark
              ? AppColors.danger.withValues(alpha: 0.2)
              : AppColors.dangerLight;
          fg = AppColors.danger;
          leading = const Icon(
            Icons.cancel_rounded,
            size: 14,
            color: AppColors.danger,
          );
          label = 'غير متاح';
        } else {
          bg = isDark
              ? Colors.blueGrey.withValues(alpha: 0.25)
              : Colors.blueGrey.withValues(alpha: 0.12);
          fg = isDark ? Colors.blueGrey.shade200 : Colors.blueGrey.shade700;
          leading = Icon(
            Icons.help_outline_rounded,
            size: 14,
            color: fg,
          );
          label = 'غير مفحوص';
        }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
