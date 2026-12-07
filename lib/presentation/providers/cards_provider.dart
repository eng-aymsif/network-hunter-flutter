import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:networking/core/services/portal_session_service.dart';
import 'package:networking/core/utils/cards_excel_codec.dart';
import 'package:networking/core/utils/native_bridge.dart';
import 'package:networking/core/utils/sound_helper.dart';
import 'package:networking/data/datasources/database_helper.dart';
import 'package:networking/data/models/card_model.dart';
import 'package:networking/data/models/settings_model.dart';
import 'package:networking/data/models/tested_card_model.dart';
import 'package:networking/domain/engine/hunter_engine.dart';

enum CardAvailabilityCheckState {
  pending,
  checking,
  available,
  unavailable,
}

enum CardFilterType {
  all,
  available,
  unavailable,
  unused,
  used,
}

class CardsProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  final PortalSessionService _portalSession = const PortalSessionService();

  List<CardModel> _cards = [];
  bool _isLoading = false;
  String _searchQuery = '';
  CardFilterType _activeFilter = CardFilterType.all;
  final Set<int> _selectedIds = {};
  bool _isCheckingBatch = false;
  String _batchCheckStatus = '';
  int _batchCheckedCount = 0;
  int _batchTotalCount = 0;
  HunterEngine? _availabilityEngine;
  final Map<int, CardAvailabilityCheckState> _cardCheckStates = {};
  int? _currentlyCheckingCardId;

  List<TestedCardModel> _testedCards = [];
  bool _isLoadingTested = false;
  String _testedSearchQuery = '';

  bool _isAutoLoggingIn = false;
  bool _isLoggingOut = false;
  String _autoLoginStatus = '';
  String? _lastAutoConnectedCard;
  Map<String, dynamic>? _lastExportResult;

  CardFilterType get activeFilter => _activeFilter;
  String get searchQuery => _searchQuery;

  List<CardModel> get cards {
    Iterable<CardModel> filtered = _cards;
    switch (_activeFilter) {
      case CardFilterType.all:
        break;
      case CardFilterType.available:
        filtered = filtered.where((c) => c.isAvailable);
      case CardFilterType.unavailable:
        filtered = filtered.where((c) => !c.isAvailable);
      case CardFilterType.unused:
        filtered = filtered.where((c) => !c.isUsed);
      case CardFilterType.used:
        filtered = filtered.where((c) => c.isUsed);
    }
    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((c) => c.cardNumber.contains(_searchQuery));
    }
    return filtered.toList();
  }

  /// قائمة الكروت غير المستخدمة مرتبة تصاعدياً حسب أولوية الاتصال التلقائي
  List<CardModel> get unusedQueue {
    final list = _cards.where((c) => !c.isUsed).toList();
    list.sort((a, b) {
      final pa = a.priorityOrder <= 0 ? 999999 : a.priorityOrder;
      final pb = b.priorityOrder <= 0 ? 999999 : b.priorityOrder;
      if (pa != pb) return pa.compareTo(pb);
      return (a.id ?? 0).compareTo(b.id ?? 0);
    });
    return list;
  }

  bool get isAutoLoggingIn => _isAutoLoggingIn;
  bool get isLoggingOut => _isLoggingOut;
  String get autoLoginStatus => _autoLoginStatus;
  String? get lastAutoConnectedCard => _lastAutoConnectedCard;
  Map<String, dynamic>? get lastExportResult => _lastExportResult;

  List<TestedCardModel> get testedCards {
    if (_testedSearchQuery.isEmpty) return _testedCards;
    return _testedCards
        .where((c) =>
            c.cardNumber.contains(_testedSearchQuery) ||
            c.portalMessage.contains(_testedSearchQuery) ||
            c.status.contains(_testedSearchQuery))
        .toList();
  }

  bool get isLoading => _isLoading;
  bool get isLoadingTested => _isLoadingTested;
  int get totalCount => _cards.length;
  int get totalTestedCount => _testedCards.length;
  int get unusedCount => _cards.where((c) => !c.isUsed).length;
  int get usedCount => _cards.where((c) => c.isUsed).length;
  int get availableCount => _cards.where((c) => c.isAvailable).length;
  int get unavailableCount => _cards.where((c) => !c.isAvailable).length;

  Set<int> get selectedIds => _selectedIds;
  bool get isSelectionMode => _selectedIds.isNotEmpty;
  int get selectedCount => _selectedIds.length;
  bool get isCheckingBatch => _isCheckingBatch;
  String get batchCheckStatus => _batchCheckStatus;
  int get batchCheckedCount => _batchCheckedCount;
  int get batchTotalCount => _batchTotalCount;
  double? get batchProgress =>
      _batchTotalCount > 0 ? (_batchCheckedCount / _batchTotalCount).clamp(0.0, 1.0) : null;
  int? get currentlyCheckingCardId => _currentlyCheckingCardId;

  CardAvailabilityCheckState? getCardCheckState(int? cardId) {
    if (cardId == null) return null;
    return _cardCheckStates[cardId];
  }

  CardsProvider() {
    loadCards();
    loadTestedCards();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setFilter(CardFilterType filter) {
    if (_activeFilter == filter) return;
    _activeFilter = filter;
    notifyListeners();
  }

  void setTestedSearchQuery(String query) {
    _testedSearchQuery = query;
    notifyListeners();
  }

  // ==================== إدارة التحديد المتعدد ====================

  void toggleSelectCard(int cardId) {
    if (_selectedIds.contains(cardId)) {
      _selectedIds.remove(cardId);
    } else {
      _selectedIds.add(cardId);
    }
    notifyListeners();
  }

  void selectAll() {
    _selectedIds.clear();
    for (final c in cards) {
      if (c.id != null) _selectedIds.add(c.id!);
    }
    notifyListeners();
  }

  void selectUnused() {
    _selectedIds.clear();
    for (final c in cards) {
      if (!c.isUsed && c.id != null) {
        _selectedIds.add(c.id!);
      }
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectedIds.clear();
    notifyListeners();
  }

  // ==================== تحميل وتعديل البيانات ====================

  Future<void> loadCards() async {
    _isLoading = true;
    notifyListeners();
    try {
      _cards = await _db.getAllFoundCards();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadTestedCards({bool silent = false}) async {
    if (!silent) {
      _isLoadingTested = true;
      notifyListeners();
    }
    try {
      _testedCards = await _db.getAllTestedCards();
    } finally {
      if (!silent) {
        _isLoadingTested = false;
      }
      notifyListeners();
    }
  }

  /// إضافة أو تحديث كرت تم اختباره بشكل فوري ولحظي دون وميض تحميل
  void onTestedCardRecorded({
    required String cardNumber,
    required String status,
    required String portalMessage,
  }) {
    final now = DateTime.now();
    final nowStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';

    final newItem = TestedCardModel(
      cardNumber: cardNumber,
      testedAt: nowStr,
      status: status,
      portalMessage: portalMessage,
      isLastTested: true,
    );

    // إلغاء وسم isLastTested من باقي الكروت في الذاكرة
    for (int i = 0; i < _testedCards.length; i++) {
      if (_testedCards[i].isLastTested) {
        _testedCards[i] = _testedCards[i].copyWith(isLastTested: false);
      }
    }

    final index = _testedCards.indexWhere((c) => c.cardNumber == cardNumber);
    if (index >= 0) {
      _testedCards[index] = newItem;
    } else {
      _testedCards.insert(0, newItem);
    }
    notifyListeners();
  }

  Future<void> clearAllTestedCards() async {
    await _db.clearAllTestedCards();
    await loadTestedCards();
  }

  Future<void> toggleUsed(int cardId) async {
    await _db.toggleCardUsed(cardId);
    await loadCards();
  }

  Future<void> setUsedStatus(int cardId, bool isUsed) async {
    await _db.setCardUsedStatus(cardId, isUsed);
    await loadCards();
  }

  Future<void> setCardAvailability(int cardId, bool isAvailable) async {
    await _db.setCardAvailability(cardId, isAvailable);
    final idx = _cards.indexWhere((c) => c.id == cardId);
    if (idx >= 0) {
      _cards[idx] = _cards[idx].copyWith(isAvailable: isAvailable);
      notifyListeners();
    } else {
      await loadCards();
    }
  }

  Future<void> updateNotes(int cardId, String notes) async {
    await _db.updateCardNotes(cardId, notes);
    final idx = _cards.indexWhere((c) => c.id == cardId);
    if (idx >= 0) {
      _cards[idx] = _cards[idx].copyWith(notes: notes);
      notifyListeners();
    } else {
      await loadCards();
    }
  }

  /// إعادة ترتيب الكروت غير المستخدمة عبر السحب والإفلات وحفظ الأولوية في قاعدة البيانات
  Future<void> reorderUnusedCards(int oldIndex, int newIndex) async {
    final queue = unusedQueue;
    if (oldIndex < 0 || oldIndex >= queue.length) return;
    final targetIndex = newIndex.clamp(0, queue.length - 1);

    final moved = queue.removeAt(oldIndex);
    queue.insert(targetIndex, moved);

    final orderedIds = <int>[];
    for (int i = 0; i < queue.length; i++) {
      final id = queue[i].id;
      if (id != null) {
        orderedIds.add(id);
      }
    }

    // تحديث فوري في الذاكرة لمنع أي تأخير بصري أثناء السحب والإفلات
    final priorityMap = <int, int>{};
    for (int i = 0; i < orderedIds.length; i++) {
      priorityMap[orderedIds[i]] = i + 1;
    }
    _cards = _cards.map((c) {
      if (c.id != null && priorityMap.containsKey(c.id)) {
        return c.copyWith(priorityOrder: priorityMap[c.id]);
      }
      return c;
    }).toList();
    notifyListeners();

    await _db.updateCardsPriorityOrder(orderedIds);
    await loadCards();
  }

  /// رفع كرت مباشرة إلى صدارة رتل الاتصال التلقائي (الأولوية #1)
  Future<void> moveCardToTopPriority(int cardId) async {
    final queue = unusedQueue;
    final idx = queue.indexWhere((c) => c.id == cardId);
    if (idx <= 0) return;
    await reorderUnusedCards(idx, 0);
  }

  Future<void> deleteCard(int cardId) async {
    await _db.deleteCard(cardId);
    _selectedIds.remove(cardId);
    await loadCards();
  }

  Future<void> deleteSelectedCards() async {
    for (final id in _selectedIds.toList()) {
      await _db.deleteCard(id);
    }
    _selectedIds.clear();
    await loadCards();
  }

  Future<void> setSelectedUsedStatus(bool isUsed) async {
    if (_selectedIds.isEmpty) return;
    for (final id in _selectedIds.toList()) {
      await _db.setCardUsedStatus(id, isUsed);
    }
    await loadCards();
  }

  Future<int> copySelectedCardNumbers() async {
    if (_selectedIds.isEmpty) return 0;
    final selectedCards =
        _cards.where((c) => _selectedIds.contains(c.id)).toList();
    if (selectedCards.isEmpty) return 0;
    final text = selectedCards.map((c) => c.cardNumber).join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    return selectedCards.length;
  }

  Future<void> clearAllCards() async {
    await _db.clearAllCards();
    _selectedIds.clear();
    await loadCards();
  }

  Future<void> copyCardNumber(String number) async {
    await Clipboard.setData(ClipboardData(text: number));
  }

  // ==================== تصدير واستيراد إكسل (مطابق 100% لملف status_logs_v2.xlsx) ====================

  Future<bool> exportCardsToExcel() async {
    if (_cards.isEmpty || _selectedIds.isEmpty) return false;

    try {
      final listToExport =
          _cards.where((c) => _selectedIds.contains(c.id)).toList();
      if (listToExport.isEmpty) return false;

      final bytes = CardsExcelCodec.encodeCardsToExcelBytes(listToExport);
      if (bytes == null) return false;

      final now = DateTime.now();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final timeStr =
          '${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}-${now.second.toString().padLeft(2, '0')}';
      final fileName = 'Hunted_Cards_${dateStr}_$timeStr.xlsx';
      const excelMime =
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

      // 1. الحفظ الذكي في مجلد الملفات العام في أندرويد (Download/Network_Hunter أو Network_Hunter)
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
          'exportedCount': listToExport.length,
        };
        notifyListeners();
        return true;
      }

      return false;
    } catch (e) {
      debugPrint('Export to Excel error: $e');
      return false;
    }
  }

  /// توليد وحفظ قالب ملف Excel (.xlsx) للاستيراد في مجلد الملفات العام
  Future<bool> exportImportTemplateToExcel({
    required bool includeExampleRow,
    required String defaultLoginUrl,
  }) async {
    try {
      final bytes = CardsExcelCodec.encodeTemplateToExcelBytes(
        includeExampleRow: includeExampleRow,
        defaultLoginUrl: defaultLoginUrl,
      );
      if (bytes == null) return false;

      final suffix = includeExampleRow ? 'With_Example' : 'Empty';
      final fileName = 'Cards_Import_Template_$suffix.xlsx';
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
          'exportedCount': includeExampleRow ? 1 : 0,
        };
        notifyListeners();
        return true;
      }

      return false;
    } catch (e) {
      debugPrint('Export template to Excel error: $e');
      return false;
    }
  }

  /// تحليل ملف إكسل وإعداد معاينة الكروت قبل تأكيد الاستيراد
  ExcelImportPreview previewExcelImport({
    required Uint8List bytes,
    required String fileName,
    required String defaultLoginUrl,
    bool skipFirstRow = true,
  }) {
    final existingNumbers = <String>{
      for (final c in _cards) c.cardNumber.trim(),
    };
    return CardsExcelCodec.parseCardsFromExcelBytes(
      bytes,
      fileName: fileName,
      defaultLoginUrl: defaultLoginUrl,
      existingCardNumbers: existingNumbers,
      skipFirstRow: skipFirstRow,
    );
  }

  /// تنفيذ استيراد الكروت التي تم تأكيدها في المعاينة وحفظها في قاعدة البيانات
  Future<Map<String, int>> importParsedCards(List<CardModel> cardsToImport) async {
    if (cardsToImport.isEmpty) {
      return {'inserted': 0, 'skippedDuplicates': 0};
    }
    final result = await _db.importCardsBatch(cardsToImport);
    await loadCards();
    return result;
  }

  // ==================== مشاركة نصية منسقة بدقة ====================

  Future<void> shareFormattedCards({List<CardModel>? targetList}) async {
    final list = targetList ??
        (_selectedIds.isNotEmpty
            ? _cards.where((c) => _selectedIds.contains(c.id)).toList()
            : _cards);

    if (list.isEmpty) return;

    final StringBuffer buffer = StringBuffer();
    if (list.length == 1) {
      final c = list.first;
      buffer.writeln('تمت مشاركة الكرت بالبيانات التالية:');
      buffer.writeln('رقم الكرت : ${c.cardNumber}');
      buffer.writeln('رابط تسجيل الدخول : ${c.loginUrl}');
      buffer.writeln('وقت وتاريخ الاصطياد : ${c.foundAt}');
      buffer.writeln('حالة التوافر : ${c.isAvailable ? 'متاح' : 'غير متاح'}');
      if (c.notes.isNotEmpty) {
        buffer.writeln('ملاحظات : ${c.notes}');
      }
    } else {
      buffer.writeln('تمت مشاركة الكروت بالبيانات التالية:');
      buffer.writeln('========================================');
      for (int i = 0; i < list.length; i++) {
        final c = list[i];
        buffer.writeln('رقم الكرت : ${c.cardNumber}');
        buffer.writeln('رابط تسجيل الدخول : ${c.loginUrl}');
        buffer.writeln('وقت وتاريخ الاصطياد : ${c.foundAt}');
        buffer.writeln('حالة التوافر : ${c.isAvailable ? 'متاح' : 'غير متاح'}');
        if (c.notes.isNotEmpty) {
          buffer.writeln('ملاحظات : ${c.notes}');
        }
        if (i < list.length - 1) {
          buffer.writeln('----------------------------------------');
        }
      }
    }

    await NativeBridge.shareText(
      text: buffer.toString(),
      subject: 'كروت شبكة الواي فاي المصطادة',
    );
  }

  // ==================== فحص توفر وصلاحية الكروت ====================

  bool _isLegacyAvailabilityNote(String notes) {
    final trimmed = notes.trim();
    return trimmed == 'متاح وصالح ✓' ||
        trimmed == 'غير متاح ❌' ||
        trimmed.startsWith('تعذر الفحص');
  }

  /// إيقاف فحص التوافر التتابعي بأمان
  void stopBatchAvailabilityCheck() {
    if (!_isCheckingBatch) return;
    _batchCheckStatus = 'جاري إيقاف فحص التوافر بأمان... ⏳';
    notifyListeners();
    _availabilityEngine?.stop();
  }

  /// فحص توفر كرت مفرد باستخدام نفس آلية المحرك (تسجيل دخول ثم خروج وتطهير الجلسة)
  Future<bool?> checkSingleCardAvailability(
    CardModel card,
    SettingsModel config, {
    void Function(String logMsg)? onLog,
    HunterEngine? customEngine,
  }) async {
    final results = await checkBatchAvailability(
      [card],
      config,
      onLog: onLog,
      customEngine: customEngine,
    );
    return results[card.cardNumber];
  }

  /// فحص دفعة من الكروت المحددة بشكل تتابعي عبر آلة الحالة في HunterEngine
  Future<Map<String, bool>> checkBatchAvailability(
    List<CardModel> targetCards,
    SettingsModel config, {
    void Function(String logMsg)? onLog,
    HunterEngine? customEngine,
  }) async {
    if (targetCards.isEmpty || _isCheckingBatch) return {};

    _isCheckingBatch = true;
    _batchCheckedCount = 0;
    _batchTotalCount = targetCards.length;
    _batchCheckStatus = 'جاري تهيئة فحص توافر (${targetCards.length}) كرت...';
    _currentlyCheckingCardId = null;
    _cardCheckStates.clear();
    for (final c in targetCards) {
      if (c.id != null) {
        _cardCheckStates[c.id!] = CardAvailabilityCheckState.pending;
      }
    }
    notifyListeners();

    final cardByNumber = <String, CardModel>{
      for (final c in targetCards) c.cardNumber: c,
    };

    final engine = customEngine ??
        HunterEngine(
          db: _db,
          enforceQuota: false,
          onLog: onLog,
        );
    _availabilityEngine = engine;

    try {
      return await engine.checkCardsAvailability(
        cardNumbers: targetCards.map((c) => c.cardNumber).toList(),
        config: config,
        onCardStart: (index, total, cardNumber) async {
          final target = cardByNumber[cardNumber];
          _currentlyCheckingCardId = target?.id;
          if (target?.id != null) {
            _cardCheckStates[target!.id!] = CardAvailabilityCheckState.checking;
          }
          _batchCheckStatus =
              'جاري فحص الكرت (${index + 1}/$total): $cardNumber...';
          notifyListeners();
        },
        onCardResult: (cardNumber, isAvailable) async {
          final target = cardByNumber[cardNumber];
          if (target?.id != null) {
            _cardCheckStates[target!.id!] = isAvailable
                ? CardAvailabilityCheckState.available
                : CardAvailabilityCheckState.unavailable;
            await _db.setCardAvailability(target.id!, isAvailable);
            if (_isLegacyAvailabilityNote(target.notes)) {
              await _db.updateCardNotes(target.id!, '');
            }
            final idx = _cards.indexWhere((c) => c.id == target.id);
            if (idx >= 0) {
              _cards[idx] = _cards[idx].copyWith(
                isAvailable: isAvailable,
                notes: _isLegacyAvailabilityNote(_cards[idx].notes)
                    ? ''
                    : _cards[idx].notes,
              );
            }
          }
          _batchCheckedCount++;
          notifyListeners();
        },
      );
    } finally {
      _availabilityEngine = null;
      _isCheckingBatch = false;
      _batchCheckStatus = '';
      _batchCheckedCount = 0;
      _batchTotalCount = 0;
      _currentlyCheckingCardId = null;
      _cardCheckStates.clear();
      await loadCards();
    }
  }

  /// الاتصال وتسجيل الدخول بالكرت الآن (وإبقاء الجلسة نشطة للتصفح)
  Future<bool> loginAndConnectWithCard(
    CardModel card,
    SettingsModel config, {
    bool isAutoLogin = false,
    Dio? customDio,
  }) async {
    final isSuccess = await _portalSession.loginWithCard(
      cardNumber: card.cardNumber,
      config: config,
      customDio: customDio,
    );

    if (isSuccess) {
      if (card.id != null) {
        await _db.setCardUsedStatus(card.id!, true);
        await _db.updateCardNotes(
          card.id!,
          isAutoLogin ? 'تم الاتصال تلقائياً ✓' : 'متصل حالياً ✓',
        );
      }
      await loadCards();
      return true;
    } else {
      if (card.id != null) {
        if (isAutoLogin) {
          await _db.setCardUsedStatus(card.id!, true);
          await _db.updateCardNotes(card.id!, 'منتهي/غير متاح (تخطي تلقائي) ❌');
        } else {
          await _db.updateCardNotes(card.id!, 'غير متاح ❌');
        }
      }
      await loadCards();
      return false;
    }
  }

  /// فحص ما إذا كانت الشبكة الحالية تطلب تسجيل دخول (انتهاء الرصيد أو تسجيل الخروج)
  Future<bool> checkPortalNeedsLogin(
    SettingsModel config, {
    Dio? customDio,
    bool? nativeCaptiveOverride,
  }) {
    return _portalSession.checkPortalNeedsLogin(
      config,
      customDio: customDio,
      nativeCaptiveOverride: nativeCaptiveOverride,
    );
  }

  /// تنفيذ الاتصال التلقائي بالسحب المتسلسل من رتل الكروت المصطادة غير المستخدمة
  /// يعمل فقط إذا:
  /// 1. الميزة مفعلة في الإعدادات (config.autoLoginWithHuntedCards == true)
  /// 2. محرك الفحص والاصطياد متوقف تماماً (!isEngineRunning)
  /// 3. توجد كروت مصطادة غير مستخدمة (unusedQueue.isNotEmpty)
  Future<String?> triggerAutoLoginIfNeeded({
    required SettingsModel config,
    required bool isEngineRunning,
    bool forceAttempt = false,
    Dio? customDio,
    void Function(String logMsg)? onLog,
  }) async {
    // التحقق الصارم من الشروط الثلاثة
    if (!config.autoLoginWithHuntedCards) return null;
    if (isEngineRunning) return null;
    final queue = unusedQueue;
    if (queue.isEmpty) return null;
    if (_isAutoLoggingIn) return null;

    _isAutoLoggingIn = true;
    notifyListeners();

    try {
      if (!forceAttempt) {
        final needsLogin = await checkPortalNeedsLogin(
          config,
          customDio: customDio,
        );
        if (!needsLogin) {
          return null;
        }
      }

      onLog?.call(
        '🔌 [الاتصال التلقائي]: تم رصد حاجة الشبكة لتسجيل الدخول — بدء الاتصال حسب ترتيب الأولوية (${queue.length} كرت متاح)...',
      );

      for (int i = 0; i < queue.length; i++) {
        // إذا بدأ المستخدم الفحص والاصطياد أثناء المحاولة، نتوقف فوراً
        if (!config.autoLoginWithHuntedCards) break;

        final card = queue[i];
        _autoLoginStatus =
            'جاري الاتصال التلقائي بالكرت #${i + 1}: ${card.cardNumber}...';
        notifyListeners();

        onLog?.call(
          '  🔄 محاولة الاتصال التلقائي بالكرت #${i + 1}: ${card.cardNumber}...',
        );

        final connected = await loginAndConnectWithCard(
          card,
          config,
          isAutoLogin: true,
          customDio: customDio,
        );

        if (connected) {
          _lastAutoConnectedCard = card.cardNumber;
          _autoLoginStatus = 'تم الاتصال تلقائياً بالكرت: ${card.cardNumber} ✓';
          onLog?.call(
            '  ✅ نجح الاتصال التلقائي بالشبكة عبر الكرت (${card.cardNumber}) وتم تحويل حالته إلى مستخدم.',
          );
          await SoundHelper.playAlert(isError: false, settings: config);
          await NativeBridge.showAlertNotification(
            title: '🔌 تم الاتصال التلقائي بالشبكة بنجاح!',
            body:
                'تم تسجيل الدخول تلقائياً بالكرت رقم: ${card.cardNumber} وتحويل حالته إلى مستخدم.',
            isError: false,
            alertType: 'success',
            playSound: false,
          );
          return card.cardNumber;
        } else {
          onLog?.call(
            '  ❌ فشل الكرت (${card.cardNumber}) (منتهي أو غير صالح) — الانتقال للكرت التالي في قائمة الأولوية...',
          );
        }
      }

      _autoLoginStatus = 'تعذر الاتصال: لم ينجح أي كرت من القائمة';
      return null;
    } finally {
      _isAutoLoggingIn = false;
      notifyListeners();
    }
  }

  /// تسجيل الخروج الفوري من أي كرت متصل في البوابة ومسح كافة الكوكيز والكاش وبيانات التخزين
  Future<bool> logoutAndClearCacheAndCookies(
    SettingsModel config, {
    Dio? customDio,
    void Function(String logMsg)? onLog,
  }) async {
    if (_isLoggingOut) return false;
    _isLoggingOut = true;
    notifyListeners();

    try {
      onLog?.call(
        '🚪 [تسجيل الخروج وتطهير الجلسة]: جاري إرسال أوامر الخروج لبوابة الشبكة ومسح الكاش والكوكيز...',
      );

      await _portalSession.logoutAndPurgeSession(config, customDio: customDio);

      // تحديث ملاحظات الكروت التي كانت تحمل حالة "متصل حالياً"
      for (final c in _cards) {
        if (c.id != null &&
            (c.notes.contains('متصل حالياً') ||
                c.notes.contains('تم الاتصال تلقائياً'))) {
          await _db.updateCardNotes(c.id!, 'تم تسجيل الخروج 🚪');
        }
      }
      _lastAutoConnectedCard = null;
      _autoLoginStatus = 'تم تسجيل الخروج ومسح الكوكيز والكاش بنجاح 🧹';
      await loadCards();

      onLog?.call(
        '✅ [تسجيل الخروج وتطهير الجلسة]: تم الخروج من الكرت المتصل وتطهير الكاش والكوكيز بالكامل.',
      );
      return true;
    } catch (e) {
      onLog?.call('⚠️ حدث خطأ أثناء تسجيل الخروج وتطهير الكاش: $e');
      return false;
    } finally {
      _isLoggingOut = false;
      notifyListeners();
    }
  }
}
