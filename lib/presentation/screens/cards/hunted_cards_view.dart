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

/// التبويب الأول: الكروت المصطادة بنجاح (هيدر ذكي عائم قابل للاختفاء + بطاقات عصرية + إبراز الكرت المتصل)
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
        estimatedOffset = rowIndex * 148.0 - (position.viewportDimension * 0.35);
      } else {
        estimatedOffset =
            targetIndex * 128.0 - (position.viewportDimension * 0.35);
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
    final enableWifiName = settingsProv.settings.enableCardWifiName;
    final cards = cardsProv.getFilteredCards(
      enableCardWifiName: enableWifiName,
    );
    final isSelectionMode = cardsProv.isSelectionMode;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // ارتفاع الهيدر العائم القابل للاختفاء التلقائي عند التمرير
    final double floatingHeaderHeight = enableWifiName ? 138.0 : 100.0;

    return Column(
      children: [
        // شريط التحديد المتعدد وشريط تقدم فحص التوافر يبقيان ثابتين فقط أثناء نشاطهما
        if (isSelectionMode || cardsProv.isCheckingBatch)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: Theme.of(context).cardColor,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isSelectionMode)
                  _buildSelectionActionBar(
                    context,
                    cardsProv,
                    settingsProv,
                    isDark,
                  ),
                if (cardsProv.isCheckingBatch) ...[
                  if (isSelectionMode) const SizedBox(height: 6),
                  _buildBatchProgressBanner(cardsProv, isDark),
                ],
              ],
            ),
          ),

        // محتوى التبويب مع هيدر ذكي يختفي عند التمرير للأسفل ويعود فوراً عند التمرير للأعلى
        Expanded(
          child: cardsProv.isLoading
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(
                  builder: (context, listConstraints) {
                    final isMultiColumn = listConstraints.maxWidth >= 760;
                    _scheduleAutoScrollToCheckingCard(
                      cards,
                      cardsProv.currentlyCheckingCardId,
                      isMultiColumn,
                      listConstraints.maxWidth,
                    );

                    return CustomScrollView(
                      controller: _cardsScrollController,
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      slivers: [
                        if (!isSelectionMode)
                          SliverPersistentHeader(
                            floating: true,
                            delegate: _FloatingCardsHeaderDelegate(
                              height: floatingHeaderHeight,
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).cardColor,
                                  border: Border(
                                    bottom: BorderSide(
                                      color: Theme.of(context)
                                          .dividerColor
                                          .withValues(alpha: 0.4),
                                      width: 0.8,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildSearchToolbarRow(
                                      context,
                                      cardsProv,
                                      settingsProv,
                                    ),
                                    if (enableWifiName) ...[
                                      const SizedBox(height: 5),
                                      _buildLiveWifiBar(
                                        context,
                                        cardsProv,
                                        settingsProv,
                                        isDark,
                                      ),
                                    ],
                                    const SizedBox(height: 5),
                                    _buildFilterChipsRow(context, cardsProv),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        if (cards.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 24,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.08),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.inventory_2_outlined,
                                        size: 46,
                                        color: Colors.grey.shade400,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'لا توجد كروت مطابقة للعرض حالياً',
                                      style: TextStyle(
                                        fontFamily: 'Cairo',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else if (isMultiColumn)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
                            sliver: SliverGrid(
                              gridDelegate:
                                  SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 540,
                                    mainAxisExtent:
                                        (settingsProv.settings.enableCardNotes
                                                ? 196
                                                : 162) +
                                            (enableWifiName ? 34 : 0),
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 10,
                                  ),
                              delegate: SliverChildBuilderDelegate(
                                (ctx, index) => _buildModernCardItem(
                                  ctx,
                                  cards[index],
                                  cardsProv,
                                  settingsProv,
                                  isDark,
                                  isSelectionMode,
                                  enableWifiName,
                                ),
                                childCount: cards.length,
                              ),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 32),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (ctx, index) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _buildModernCardItem(
                                    ctx,
                                    cards[index],
                                    cardsProv,
                                    settingsProv,
                                    isDark,
                                    isSelectionMode,
                                    enableWifiName,
                                  ),
                                ),
                                childCount: cards.length,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSearchToolbarRow(
    BuildContext context,
    CardsProvider cardsProv,
    SettingsProvider settingsProv,
  ) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 38,
            child: TextField(
              controller: _huntedSearchCtrl,
              onChanged: (q) => cardsProv.setSearchQuery(q),
              style: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'البحث عن رقم كرت...',
                hintStyle: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                ),
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 34,
                ),
                suffixIcon: cardsProv.searchQuery.isNotEmpty
                    ? IconButton(
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.clear_rounded, size: 17),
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
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: Colors.grey.withValues(alpha: 0.3),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: Colors.grey.withValues(alpha: 0.25),
                  ),
                ),
                filled: true,
                fillColor: Theme.of(context).scaffoldBackgroundColor,
              ),
            ),
          ),
        ),
        if (settingsProv.settings.enableExcelImportExport) ...[
          const SizedBox(width: 4),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            tooltip: 'استيراد كروت من ملف Excel (.xlsx)',
            icon: const Icon(
              Icons.file_upload_rounded,
              color: AppColors.success,
              size: 21,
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
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
          icon: const Icon(Icons.more_vert_rounded, size: 21),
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
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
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
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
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
    );
  }

  Widget _buildFilterChipsRow(BuildContext context, CardsProvider cardsProv) {
    return SizedBox(
      height: 32,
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
            selected: cardsProv.activeFilter == CardFilterType.available,
            color: AppColors.success,
            onSelected: () => cardsProv.setFilter(CardFilterType.available),
          ),
          const SizedBox(width: 6),
          _buildFilterChip(
            context: context,
            label: 'غير متاح',
            count: cardsProv.unavailableCount,
            selected: cardsProv.activeFilter == CardFilterType.unavailable,
            color: AppColors.danger,
            onSelected: () => cardsProv.setFilter(CardFilterType.unavailable),
          ),
          const SizedBox(width: 6),
          _buildFilterChip(
            context: context,
            label: 'غير مفحوص',
            count: cardsProv.uncheckedCount,
            selected: cardsProv.activeFilter == CardFilterType.unchecked,
            color: Colors.blueGrey,
            onSelected: () => cardsProv.setFilter(CardFilterType.unchecked),
          ),
          const SizedBox(width: 6),
          _buildFilterChip(
            context: context,
            label: 'غير مستخدم',
            count: cardsProv.unusedCount,
            selected: cardsProv.activeFilter == CardFilterType.unused,
            color: AppColors.accent,
            onSelected: () => cardsProv.setFilter(CardFilterType.unused),
          ),
          const SizedBox(width: 6),
          _buildFilterChip(
            context: context,
            label: 'مستخدم',
            count: cardsProv.usedCount,
            selected: cardsProv.activeFilter == CardFilterType.used,
            color: AppColors.purple,
            onSelected: () => cardsProv.setFilter(CardFilterType.used),
          ),
        ],
      ),
    );
  }

  Widget _buildBatchProgressBanner(CardsProvider cardsProv, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.primary.withValues(alpha: 0.16)
            : AppColors.primaryLight,
        borderRadius: BorderRadius.circular(10),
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
                onPressed: () => cardsProv.stopBatchAvailabilityCheck(),
                icon: const Icon(
                  Icons.stop_circle_outlined,
                  size: 16,
                  color: AppColors.danger,
                ),
                label: Text(
                  cardsProv.isStoppingBatch ? 'فرض الإيقاف' : 'إيقاف',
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
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: cardsProv.batchProgress),
          ),
        ],
      ),
    );
  }

  /// بطاقة الكرت بتصميم عصري أنيق وإبراز واضح للكرت المتصل حالياً ("متصل الآن ●")
  Widget _buildModernCardItem(
    BuildContext context,
    CardModel card,
    CardsProvider cardsProv,
    SettingsProvider settingsProv,
    bool isDark,
    bool isSelectionMode,
    bool enableWifiName,
  ) {
    final isSelected = cardsProv.selectedIds.contains(card.id);
    final checkState = cardsProv.getCardCheckState(card.id);
    final isCurrentlyChecking =
        checkState == CardAvailabilityCheckState.checking;
    final isConnected = card.isCurrentlyConnected;
    final itemKey = card.id != null
        ? _cardItemKeys.putIfAbsent(card.id!, () => GlobalKey())
        : null;

    final Color accentBarColor = isConnected
        ? AppColors.success
        : (isCurrentlyChecking
            ? AppColors.primary
            : (card.isUsed ? Colors.grey.shade400 : AppColors.accent));

    final Color borderColor = isConnected
        ? AppColors.success
        : (isCurrentlyChecking || isSelected
            ? AppColors.primary
            : (isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.grey.withValues(alpha: 0.18)));

    final double borderWidth = isConnected
        ? 2.2
        : (isCurrentlyChecking ? 2.0 : (isSelected ? 1.6 : 1.0));

    return AnimatedContainer(
      key: itemKey,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: isConnected
            ? LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: isDark
                    ? [
                        AppColors.success.withValues(alpha: 0.22),
                        Theme.of(context).cardColor,
                      ]
                    : [
                        AppColors.success.withValues(alpha: 0.11),
                        Colors.white,
                      ],
              )
            : null,
        color: isConnected
            ? null
            : (isCurrentlyChecking
                ? (isDark
                    ? AppColors.primary.withValues(alpha: 0.16)
                    : AppColors.primary.withValues(alpha: 0.05))
                : Theme.of(context).cardColor),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: isConnected
            ? [
                BoxShadow(
                  color: AppColors.success.withValues(alpha: isDark ? 0.3 : 0.22),
                  blurRadius: 14,
                  spreadRadius: 1,
                  offset: const Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.045),
                  blurRadius: isCurrentlyChecking ? 10 : 6,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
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
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // شريط تمييز جانبي أنيق يوضح حالة الكرت بنظرة سريعة
                Container(
                  width: isConnected ? 5.5 : 4.0,
                  decoration: BoxDecoration(
                    color: accentBarColor,
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // الصف العلوي: رقم الكرت + شارات الحالة
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  if (isSelectionMode)
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        end: 4,
                                      ),
                                      child: Checkbox(
                                        visualDensity: VisualDensity.compact,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        value: isSelected,
                                        onChanged: (_) {
                                          if (card.id != null) {
                                            cardsProv.toggleSelectCard(
                                              card.id!,
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                  if (isConnected)
                                    const Padding(
                                      padding: EdgeInsetsDirectional.only(
                                        end: 7,
                                      ),
                                      child: _PulsingLiveDot(
                                        color: AppColors.success,
                                        size: 11,
                                      ),
                                    )
                                  else
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        end: 6,
                                      ),
                                      child: Icon(
                                        card.isUsed
                                            ? Icons.check_circle_rounded
                                            : Icons.radio_button_unchecked,
                                        color: card.isUsed
                                            ? Colors.grey.shade500
                                            : AppColors.success,
                                        size: 18,
                                      ),
                                    ),
                                  Flexible(
                                    child: Text(
                                      card.cardNumber,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Consolas',
                                        fontSize: isConnected ? 18 : 16.5,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.4,
                                        color: isConnected
                                            ? AppColors.success
                                            : (card.isUsed
                                                ? Colors.grey
                                                : AppColors.primary),
                                        decoration: (card.isUsed &&
                                                !isConnected)
                                            ? TextDecoration.lineThrough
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
                                _buildUsageOrActiveBadge(
                                  context,
                                  card,
                                  isDark,
                                ),
                              ],
                            ),
                          ],
                        ),

                        // سطر اسم الشبكة الكامل بدون قص (يظهر فقط عند تفعيل خيار اسم الشبكة في الإعدادات)
                        if (enableWifiName && card.wifiName.isNotEmpty) ...[
                          const SizedBox(height: 7),
                          _buildWifiBadge(
                            context,
                            card.wifiName,
                            cardsProv.currentWifiSsid,
                          ),
                        ],

                        // شريط الملاحظات التلقائية (الوقت والتحميل المتبقي / حالة الاتصال)
                        if (card.autoNotes.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: isConnected
                                  ? AppColors.success
                                      .withValues(alpha: isDark ? 0.16 : 0.1)
                                  : (isDark
                                      ? AppColors.primary
                                          .withValues(alpha: 0.15)
                                      : Colors.blueGrey
                                          .withValues(alpha: 0.07)),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: (isConnected
                                        ? AppColors.success
                                        : AppColors.primary)
                                    .withValues(alpha: 0.22),
                                width: 0.7,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Icon(
                                    isConnected
                                        ? Icons.bolt_rounded
                                        : Icons.info_outline_rounded,
                                    size: 14,
                                    color: isConnected
                                        ? AppColors.success
                                        : AppColors.accent,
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

                        // شريط ملاحظات المستخدم (مستقل تماماً)
                        if (settingsProv.settings.enableCardNotes &&
                            card.notes.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.accent.withValues(alpha: 0.14)
                                  : AppColors.primaryLight
                                      .withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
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

                        const SizedBox(height: 7),
                        Divider(
                          height: 1,
                          color: Colors.grey.withValues(alpha: 0.16),
                        ),
                        const SizedBox(height: 4),

                        // الصف السفلي المدمج: التاريخ + أزرار الإجراءات السريعة
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: 12.5,
                                    color: Colors.grey.shade500,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      card.foundAt,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Cairo',
                                        fontSize: 10.5,
                                        color: Colors.grey.shade500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildMiniActionIcon(
                                  tooltip: 'تبديل حالة الاستخدام',
                                  icon: card.isUsed
                                      ? Icons.undo_rounded
                                      : Icons.check_rounded,
                                  color: AppColors.primary,
                                  onPressed: () {
                                    if (card.id != null) {
                                      cardsProv.toggleUsed(card.id!);
                                    }
                                  },
                                ),
                                _buildMiniActionIcon(
                                  tooltip: 'نسخ الرقم',
                                  icon: Icons.copy_rounded,
                                  color: AppColors.accent,
                                  onPressed: () {
                                    cardsProv.copyCardNumber(card.cardNumber);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'تم نسخ الرقم: ${card.cardNumber}',
                                          style: const TextStyle(
                                            fontFamily: 'Cairo',
                                          ),
                                        ),
                                        duration: const Duration(seconds: 1),
                                      ),
                                    );
                                  },
                                ),
                                _buildMiniActionIcon(
                                  tooltip: 'حذف',
                                  icon: Icons.delete_outline_rounded,
                                  color: AppColors.danger,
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
                                _buildMiniActionIcon(
                                  tooltip: 'المزيد من الإجراءات',
                                  icon: Icons.more_vert_rounded,
                                  color: AppColors.primary,
                                  onPressed: () {
                                    CardsDialogs.showCardOptionsSheet(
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMiniActionIcon({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(5),
      constraints: const BoxConstraints(minWidth: 32, minHeight: 30),
      icon: Icon(icon, size: 17.5, color: color),
      onPressed: onPressed,
    );
  }

  Widget _buildUsageOrActiveBadge(
    BuildContext context,
    CardModel card,
    bool isDark,
  ) {
    if (card.isCurrentlyConnected) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF00C853), Color(0xFF009624)],
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: AppColors.success.withValues(alpha: 0.35),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PulsingLiveDot(color: Colors.white, size: 7),
            SizedBox(width: 5),
            Text(
              'متصل الآن',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: card.isUsed
            ? (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.grey.shade200)
            : (isDark
                ? AppColors.success.withValues(alpha: 0.16)
                : AppColors.successLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        card.isUsed ? '✅ مستخدم' : '⭕ غير مستخدم',
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: card.isUsed
              ? (isDark ? Colors.grey.shade300 : Colors.grey.shade700)
              : AppColors.success,
        ),
      ),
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
    final enableWifiName = settingsProv.settings.enableCardWifiName;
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
                          final selected = cardsProv
                              .getFilteredCards(
                                enableCardWifiName: enableWifiName,
                              )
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
                if (enableWifiName) ...[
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
                ],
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
                  onPressed: () => cardsProv.shareFormattedCards(
                    includeWifiName: enableWifiName,
                  ),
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

    return SizedBox(
      height: 32,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
            Icon(barIcon, size: 15, color: barColor),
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
                    fontSize: 10.5,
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warning,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'منح الإذن',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 9.5,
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warning,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'تفعيل GPS',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 9.5,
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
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
                      fontSize: 9.5,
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
              const SizedBox(width: 2),
              PopupMenuButton<String>(
                tooltip: 'فلترة حسب اسم الشبكة',
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.filter_list_rounded,
                  size: 17,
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
                                    w.toLowerCase() ==
                                        currentWifi.toLowerCase()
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
            if (hasCurrentWifi &&
                currentCount > 0 &&
                !cardsProv.isCheckingBatch)
              IconButton(
                tooltip: 'فحص توافر كروت الشبكة الحالية فقط',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                icon: const Icon(
                  Icons.wifi_tethering,
                  size: 16,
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
                  final matching = cardsProv
                      .getFilteredCards(enableCardWifiName: true)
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
          width: 11,
          height: 11,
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
          size: 13,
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
          size: 13,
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
          size: 13,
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
            size: 13,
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
            size: 13,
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
            size: 13,
            color: fg,
          );
          label = 'غير مفحوص';
        }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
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
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Delegate للهيدر العائم القابل للاختفاء بسلاسة عند التمرير للأسفل والعودة فور التمرير للأعلى
class _FloatingCardsHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;

  const _FloatingCardsHeaderDelegate({
    required this.height,
    required this.child,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(covariant _FloatingCardsHeaderDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

/// نقطة خضراء نابضة (Live Beacon) لإبراز الكرت المتصل حالياً بشكل أنيق وملفت
class _PulsingLiveDot extends StatefulWidget {
  final Color color;
  final double size;

  const _PulsingLiveDot({required this.color, this.size = 10});

  @override
  State<_PulsingLiveDot> createState() => _PulsingLiveDotState();
}

class _PulsingLiveDotState extends State<_PulsingLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _scale = Tween<double>(begin: 0.78, end: 1.25).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
    _opacity = Tween<double>(begin: 0.55, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) => Transform.scale(
        scale: _scale.value,
        child: Opacity(
          opacity: _opacity.value,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: widget.color.withValues(alpha: 0.55),
                  blurRadius: 6,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
