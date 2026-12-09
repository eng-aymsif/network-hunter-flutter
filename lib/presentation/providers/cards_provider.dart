import 'dart:async';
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
  unchecked,
  unused,
  used,
}

enum AvailabilityCheckItemStatus {
  available,
  unavailable,
  skippedNetworkMismatch,
  notChecked,
}

class AvailabilityCheckItemSummary {
  final int? cardId;
  final String cardNumber;
  final String cardWifiName;
  final AvailabilityCheckItemStatus status;
  final String detail;

  const AvailabilityCheckItemSummary({
    required this.cardId,
    required this.cardNumber,
    required this.cardWifiName,
    required this.status,
    this.detail = '',
  });
}

class BatchAvailabilitySummary {
  final String currentWifiSsid;
  final bool wasStopped;
  final List<AvailabilityCheckItemSummary> items;

  const BatchAvailabilitySummary({
    required this.currentWifiSsid,
    required this.wasStopped,
    required this.items,
  });

  int get totalCount => items.length;
  List<AvailabilityCheckItemSummary> get availableItems => items
      .where((i) => i.status == AvailabilityCheckItemStatus.available)
      .toList();
  List<AvailabilityCheckItemSummary> get unavailableItems => items
      .where((i) => i.status == AvailabilityCheckItemStatus.unavailable)
      .toList();
  List<AvailabilityCheckItemSummary> get skippedMismatchItems => items
      .where(
        (i) => i.status == AvailabilityCheckItemStatus.skippedNetworkMismatch,
      )
      .toList();
  List<AvailabilityCheckItemSummary> get notCheckedItems => items
      .where((i) => i.status == AvailabilityCheckItemStatus.notChecked)
      .toList();
  int get checkedCount => availableItems.length + unavailableItems.length;
}

class CardsProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  final PortalSessionService _portalSession = const PortalSessionService();

  List<CardModel> _cards = [];
  bool _isLoading = false;
  String _searchQuery = '';
  CardFilterType _activeFilter = CardFilterType.all;
  String _currentWifiSsid = '';
  WifiConnectionInfo _wifiConnectionInfo = const WifiConnectionInfo(
    isWifiConnected: false,
    ssid: '',
  );
  bool _onlyCurrentWifi = false;
  String? _selectedWifiFilter;
  final Set<int> _selectedIds = {};
  bool _isCheckingBatch = false;
  bool _isStoppingBatch = false;
  String _batchCheckStatus = '';
  int _batchCheckedCount = 0;
  int _batchTotalCount = 0;
  int _batchRunId = 0;
  Timer? _batchStopWatchdog;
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
  String get currentWifiSsid => _currentWifiSsid;
  WifiConnectionInfo get wifiConnectionInfo => _wifiConnectionInfo;
  bool get isWifiConnected => _wifiConnectionInfo.isWifiConnected;
  bool get onlyCurrentWifi => _onlyCurrentWifi;
  String? get selectedWifiFilter => _selectedWifiFilter;

  List<String> get distinctCardWifiNames {
    final names = <String>{};
    for (final c in _cards) {
      final w = c.wifiName.trim();
      if (w.isNotEmpty) names.add(w);
    }
    final list = names.toList()..sort();
    return list;
  }

  int get currentWifiCardsCount {
    final cur = _currentWifiSsid.trim().toLowerCase();
    if (cur.isEmpty) return 0;
    return _cards.where((c) => c.wifiName.trim().toLowerCase() == cur).length;
  }

  List<CardModel> get cards => getFilteredCards(enableCardWifiName: true);

  List<CardModel> getFilteredCards({required bool enableCardWifiName}) {
    Iterable<CardModel> filtered = _cards;
    if (enableCardWifiName) {
      if (_onlyCurrentWifi && _currentWifiSsid.trim().isNotEmpty) {
        final cur = _currentWifiSsid.trim().toLowerCase();
        filtered =
            filtered.where((c) => c.wifiName.trim().toLowerCase() == cur);
      } else if (_selectedWifiFilter != null &&
          _selectedWifiFilter!.trim().isNotEmpty) {
        final target = _selectedWifiFilter!.trim().toLowerCase();
        filtered =
            filtered.where((c) => c.wifiName.trim().toLowerCase() == target);
      }
    }
    switch (_activeFilter) {
      case CardFilterType.all:
        break;
      case CardFilterType.available:
        filtered = filtered.where((c) => c.isAvailable == true);
      case CardFilterType.unavailable:
        filtered = filtered.where((c) => c.isAvailable == false);
      case CardFilterType.unchecked:
        filtered = filtered.where((c) => c.isAvailable == null);
      case CardFilterType.unused:
        filtered = filtered.where((c) => !c.isUsed);
      case CardFilterType.used:
        filtered = filtered.where((c) => c.isUsed);
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filtered = filtered.where(
        (c) =>
            c.cardNumber.toLowerCase().contains(q) ||
            (enableCardWifiName && c.wifiName.toLowerCase().contains(q)) ||
            c.notes.toLowerCase().contains(q),
      );
    }
    final result = filtered.toList();
    // تثبيت الكرت المتصل حالياً ("متصل الآن ●") في صدارة القائمة تلقائياً
    final activeIdx = result.indexWhere((c) => c.isCurrentlyConnected);
    if (activeIdx > 0) {
      final activeCard = result.removeAt(activeIdx);
      result.insert(0, activeCard);
    }
    return result;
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
  int get availableCount => _cards.where((c) => c.isAvailable == true).length;
  int get unavailableCount =>
      _cards.where((c) => c.isAvailable == false).length;
  int get uncheckedCount => _cards.where((c) => c.isAvailable == null).length;

  Set<int> get selectedIds => _selectedIds;
  bool get isSelectionMode => _selectedIds.isNotEmpty;
  int get selectedCount => _selectedIds.length;
  bool get isCheckingBatch => _isCheckingBatch;
  bool get isStoppingBatch => _isStoppingBatch;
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
    refreshCurrentWifiSsid();
  }

  Future<String> refreshCurrentWifiSsid() async {
    final info = await NativeBridge.getWifiConnectionInfo();
    final changed = info.ssid != _currentWifiSsid ||
        info.isWifiConnected != _wifiConnectionInfo.isWifiConnected ||
        info.hasLocationPermission !=
            _wifiConnectionInfo.hasLocationPermission ||
        info.isLocationEnabled != _wifiConnectionInfo.isLocationEnabled;
    _wifiConnectionInfo = info;
    _currentWifiSsid = info.ssid;
    if (info.ssid.isNotEmpty) {
      await _db.recordKnownWifiSsid(info.ssid);
    }
    if (changed) {
      notifyListeners();
    }
    return _currentWifiSsid;
  }

  void setCurrentWifiSsid(String ssid) {
    final trimmed = ssid.trim();
    final changed = trimmed != _currentWifiSsid ||
        (trimmed.isNotEmpty && !_wifiConnectionInfo.isWifiConnected);
    _currentWifiSsid = trimmed;
    if (trimmed.isNotEmpty) {
      _wifiConnectionInfo = WifiConnectionInfo(
        isWifiConnected: true,
        ssid: trimmed,
        hasLocationPermission: true,
        isLocationEnabled: true,
      );
      _db.recordKnownWifiSsid(trimmed);
    } else {
      refreshCurrentWifiSsid();
    }
    if (changed) {
      notifyListeners();
    }
  }

  void toggleOnlyCurrentWifi() {
    _onlyCurrentWifi = !_onlyCurrentWifi;
    if (_onlyCurrentWifi) {
      _selectedWifiFilter = null;
    }
    notifyListeners();
  }

  void setWifiFilter(String? wifiName) {
    final trimmed = wifiName?.trim();
    _selectedWifiFilter = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    if (_selectedWifiFilter != null) {
      _onlyCurrentWifi = false;
    }
    notifyListeners();
  }

  /// جلب جميع أسماء شبكات الواي فاي المتاحة (المتصلة حالياً أولاً، ثم المحفوظة/القريبة بالجهاز، ثم المعروفة)
  Future<List<String>> getAvailableWifiNetworks() async {
    final merged = <String>{};
    final current = await refreshCurrentWifiSsid();
    if (current.isNotEmpty) merged.add(current);

    final nativeSaved = await NativeBridge.getSavedWifiNetworks();
    for (final s in nativeSaved) {
      final trimmed = s.trim();
      if (trimmed.isNotEmpty) {
        merged.add(trimmed);
        await _db.recordKnownWifiSsid(trimmed);
      }
    }

    final known = await _db.getKnownWifiSsids();
    for (final s in known) {
      if (s.trim().isNotEmpty) merged.add(s.trim());
    }

    for (final c in _cards) {
      if (c.wifiName.trim().isNotEmpty) merged.add(c.wifiName.trim());
    }

    return merged.toList();
  }

  void selectCardIds(Iterable<int> ids) {
    _selectedIds
      ..clear()
      ..addAll(ids);
    notifyListeners();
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
      final loaded = await _db.getAllFoundCards();
      bool migratedAny = false;
      for (final card in loaded) {
        if (card.id != null && _isLegacyAutoNote(card.notes)) {
          final legacyText = card.notes.trim();
          final mergedAuto = card.autoNotes.trim().isEmpty
              ? legacyText
              : card.autoNotes;
          await _db.updateCardAutoNotes(card.id!, mergedAuto);
          await _db.updateCardNotes(card.id!, '');
          migratedAny = true;
        }
      }
      _cards = migratedAny ? await _db.getAllFoundCards() : loaded;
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

  Future<void> setCardAvailability(int cardId, bool? isAvailable) async {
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

  Future<void> updateAutoNotes(int cardId, String autoNotes) async {
    await _db.updateCardAutoNotes(cardId, autoNotes);
    final idx = _cards.indexWhere((c) => c.id == cardId);
    if (idx >= 0) {
      _cards[idx] = _cards[idx].copyWith(autoNotes: autoNotes);
      notifyListeners();
    } else {
      await loadCards();
    }
  }

  Future<void> updateCardWifiName(int cardId, String wifiName) async {
    final trimmed = wifiName.trim();
    await _db.updateCardWifiName(cardId, trimmed);
    final idx = _cards.indexWhere((c) => c.id == cardId);
    if (idx >= 0) {
      _cards[idx] = _cards[idx].copyWith(wifiName: trimmed);
      notifyListeners();
    } else {
      await loadCards();
    }
  }

  Future<void> updateSelectedCardsWifiName(String wifiName) async {
    if (_selectedIds.isEmpty) return;
    final trimmed = wifiName.trim();
    final ids = _selectedIds.toList();
    await _db.updateCardsWifiNameBatch(ids, trimmed);
    _cards = _cards.map((c) {
      if (c.id != null && _selectedIds.contains(c.id)) {
        return c.copyWith(wifiName: trimmed);
      }
      return c;
    }).toList();
    notifyListeners();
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

  Future<bool> exportCardsToExcel({List<CardModel>? targetCards}) async {
    final listToExport = targetCards ??
        _cards.where((c) => _selectedIds.contains(c.id)).toList();
    if (listToExport.isEmpty) return false;

    try {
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

  Future<void> shareFormattedCards({
    List<CardModel>? targetList,
    bool includeWifiName = false,
  }) async {
    final list = targetList ??
        (_selectedIds.isNotEmpty
            ? _cards.where((c) => _selectedIds.contains(c.id)).toList()
            : _cards);

    if (list.isEmpty) return;

    String availabilityLabel(bool? isAvailable) {
      if (isAvailable == true) return 'متاح';
      if (isAvailable == false) return 'غير متاح';
      return 'غير مفحوص';
    }

    final StringBuffer buffer = StringBuffer();
    if (list.length == 1) {
      final c = list.first;
      buffer.writeln('تمت مشاركة الكرت بالبيانات التالية:');
      buffer.writeln('رقم الكرت : ${c.cardNumber}');
      buffer.writeln('رابط تسجيل الدخول : ${c.loginUrl}');
      buffer.writeln('وقت وتاريخ الاصطياد : ${c.foundAt}');
      buffer.writeln('حالة التوافر : ${availabilityLabel(c.isAvailable)}');
      if (includeWifiName && c.wifiName.isNotEmpty) {
        buffer.writeln('اسم الشبكة : ${c.wifiName}');
      }
      if (c.autoNotes.isNotEmpty) {
        buffer.writeln('معلومات الكرت : ${c.autoNotes}');
      }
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
        buffer.writeln('حالة التوافر : ${availabilityLabel(c.isAvailable)}');
        if (includeWifiName && c.wifiName.isNotEmpty) {
          buffer.writeln('اسم الشبكة : ${c.wifiName}');
        }
        if (c.autoNotes.isNotEmpty) {
          buffer.writeln('معلومات الكرت : ${c.autoNotes}');
        }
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

  bool _isLegacyAutoNote(String notes) {
    final trimmed = notes.trim();
    return trimmed == 'متاح وصالح ✓' ||
        trimmed == 'غير متاح ❌' ||
        trimmed == 'متصل حالياً ✓' ||
        trimmed == 'تم الاتصال تلقائياً ✓' ||
        trimmed == 'تم تسجيل الخروج 🚪' ||
        trimmed == 'منتهي/غير متاح (تخطي تلقائي) ❌' ||
        trimmed.startsWith('تعذر الفحص');
  }

  void _finalizeBatchStateIfCurrent(int runId) {
    if (runId != _batchRunId) return;
    _batchStopWatchdog?.cancel();
    _batchStopWatchdog = null;
    _availabilityEngine = null;
    _isCheckingBatch = false;
    _isStoppingBatch = false;
    _batchCheckStatus = '';
    _batchCheckedCount = 0;
    _batchTotalCount = 0;
    _currentlyCheckingCardId = null;
    _cardCheckStates.clear();
    NativeBridge.stopForegroundService();
    notifyListeners();
  }

  /// إيقاف فحص التوافر التتابعي بأمان مع قاطع أمان فوري يمنع التعلّق
  void stopBatchAvailabilityCheck() {
    if (!_isCheckingBatch) return;
    final wasAlreadyStopping = _isStoppingBatch;
    _isStoppingBatch = true;
    _batchCheckStatus = wasAlreadyStopping
        ? 'جاري فرض إيقاف فحص التوافر فوراً... 🛑'
        : 'جاري إيقاف فحص التوافر بأمان... ⏳';
    notifyListeners();

    final engine = _availabilityEngine;
    engine?.stop(force: wasAlreadyStopping);

    final activeRunId = _batchRunId;
    _batchStopWatchdog?.cancel();
    if (wasAlreadyStopping) {
      _batchRunId++;
      _availabilityEngine = null;
      _isCheckingBatch = false;
      _isStoppingBatch = false;
      _batchCheckStatus = '';
      _batchCheckedCount = 0;
      _batchTotalCount = 0;
      _currentlyCheckingCardId = null;
      _cardCheckStates.clear();
      NativeBridge.stopForegroundService();
      notifyListeners();
      loadCards();
      return;
    }

    _batchStopWatchdog = Timer(const Duration(milliseconds: 1600), () {
      if (_isCheckingBatch && activeRunId == _batchRunId) {
        _availabilityEngine?.stop(force: true);
        _batchRunId++;
        _availabilityEngine = null;
        _isCheckingBatch = false;
        _isStoppingBatch = false;
        _batchCheckStatus = '';
        _batchCheckedCount = 0;
        _batchTotalCount = 0;
        _currentlyCheckingCardId = null;
        _cardCheckStates.clear();
        NativeBridge.stopForegroundService();
        notifyListeners();
        loadCards();
      }
    });
  }

  @override
  void dispose() {
    _batchStopWatchdog?.cancel();
    super.dispose();
  }

  /// فحص توفر كرت مفرد باستخدام نفس آلية المحرك (تسجيل دخول ثم خروج وتطهير الجلسة)
  Future<BatchAvailabilitySummary> checkSingleCardAvailability(
    CardModel card,
    SettingsModel config, {
    void Function(String logMsg)? onLog,
    HunterEngine? customEngine,
    String? currentWifiOverride,
  }) async {
    return checkBatchAvailability(
      [card],
      config,
      onLog: onLog,
      customEngine: customEngine,
      currentWifiOverride: currentWifiOverride,
    );
  }

  bool _isSameWifi(String cardWifi, String currentWifi) {
    final cw = cardWifi.trim().toLowerCase();
    final cur = currentWifi.trim().toLowerCase();
    if (cw.isEmpty) return true;
    if (cur.isEmpty) return false;
    return cw == cur;
  }

  /// فحص دفعة من الكروت المحددة بشكل تتابعي عبر آلة الحالة في HunterEngine
  /// مع التحقق من تطابق اسم الشبكة وتخطي الكروت المختلفة وإرجاع ملخص تفصيلي كامل.
  Future<BatchAvailabilitySummary> checkBatchAvailability(
    List<CardModel> targetCards,
    SettingsModel config, {
    void Function(String logMsg)? onLog,
    HunterEngine? customEngine,
    String? currentWifiOverride,
  }) async {
    if (targetCards.isEmpty || _isCheckingBatch) {
      return BatchAvailabilitySummary(
        currentWifiSsid: _currentWifiSsid,
        wasStopped: false,
        items: const [],
      );
    }

    final useWifiMatching = config.enableCardWifiName;
    final effectiveWifi = useWifiMatching
        ? (currentWifiOverride ?? await refreshCurrentWifiSsid()).trim()
        : '';

    // فصل الكروت المتطابقة مع الشبكة الحالية (أو التي بلا اسم شبكة) عن الكروت المختلفة فقط عند تفعيل ميزة اسم الشبكة
    final eligibleCards = <CardModel>[];
    final summaryByNumber = <String, AvailabilityCheckItemSummary>{};

    for (final card in targetCards) {
      if (useWifiMatching && !_isSameWifi(card.wifiName, effectiveWifi)) {
        final curLabel =
            effectiveWifi.isNotEmpty ? effectiveWifi : 'غير متصل بواي فاي';
        final detail =
            'تم التخطي — شبكة الكرت (${card.wifiName}) تختلف عن الشبكة الحالية ($curLabel)';
        summaryByNumber[card.cardNumber] = AvailabilityCheckItemSummary(
          cardId: card.id,
          cardNumber: card.cardNumber,
          cardWifiName: card.wifiName,
          status: AvailabilityCheckItemStatus.skippedNetworkMismatch,
          detail: detail,
        );
        onLog?.call('⏭️ [تخطي اختلاف الشبكة]: الكرت ${card.cardNumber} — $detail');
      } else {
        eligibleCards.add(card);
      }
    }

    if (eligibleCards.isEmpty) {
      final items = targetCards
          .map(
            (c) =>
                summaryByNumber[c.cardNumber] ??
                AvailabilityCheckItemSummary(
                  cardId: c.id,
                  cardNumber: c.cardNumber,
                  cardWifiName: c.wifiName,
                  status: AvailabilityCheckItemStatus.notChecked,
                ),
          )
          .toList();
      return BatchAvailabilitySummary(
        currentWifiSsid: effectiveWifi,
        wasStopped: false,
        items: items,
      );
    }

    _batchStopWatchdog?.cancel();
    _batchRunId++;
    final runId = _batchRunId;
    bool stoppedManually = false;

    _isCheckingBatch = true;
    _isStoppingBatch = false;
    _batchCheckedCount = 0;
    _batchTotalCount = eligibleCards.length;
    _batchCheckStatus =
        'جاري تهيئة فحص توافر (${eligibleCards.length}) كرت...';
    _currentlyCheckingCardId = null;
    _cardCheckStates.clear();
    for (final c in eligibleCards) {
      if (c.id != null) {
        _cardCheckStates[c.id!] = CardAvailabilityCheckState.pending;
      }
    }
    notifyListeners();

    final cardByNumber = <String, CardModel>{
      for (final c in eligibleCards) c.cardNumber: c,
    };

    // تشغيل خدمة الخلفية لحجز WakeLock و WifiLock مع إبقاء الشاشة حرة للانطفاء
    if (customEngine == null) {
      await NativeBridge.startForegroundService(
        title: 'Network Hunter • فحص توافر الكروت 🔍',
        body: 'جاري فحص (0/${eligibleCards.length}) كرت...',
        subText: effectiveWifi.isNotEmpty
            ? 'الشبكة: $effectiveWifi'
            : 'يعمل في الخلفية بأمان',
      );
    }

    final engine = customEngine ??
        HunterEngine(
          db: _db,
          enforceQuota: false,
          onLog: onLog,
          onFinished: () {
            if (_isStoppingBatch && runId == _batchRunId) {
              stoppedManually = true;
              _finalizeBatchStateIfCurrent(runId);
              loadCards();
            }
          },
        );
    _availabilityEngine = engine;

    try {
      await engine.checkCardsAvailability(
        cardNumbers: eligibleCards.map((c) => c.cardNumber).toList(),
        config: config,
        onCardStart: (index, total, cardNumber) async {
          if (runId != _batchRunId) return;
          final target = cardByNumber[cardNumber];
          _currentlyCheckingCardId = target?.id;
          if (target?.id != null) {
            _cardCheckStates[target!.id!] = CardAvailabilityCheckState.checking;
          }
          _batchCheckStatus =
              'جاري فحص الكرت (${index + 1}/$total): $cardNumber...';
          if (customEngine == null) {
            NativeBridge.updateForegroundNotification(
              title: 'Network Hunter • فحص توافر الكروت 🔍',
              body: 'جاري فحص (${index + 1}/$total): $cardNumber',
              subText: 'تم فحص $_batchCheckedCount من $total',
            );
          }
          notifyListeners();
        },
        onCardDetailedResult: (cardNumber, isAvailable, snapshot) async {
          if (runId != _batchRunId) return;
          final target = cardByNumber[cardNumber];
          String? nextAutoNotes;
          String? assignedWifi;
          if (isAvailable && snapshot != null && snapshot.hasAny) {
            nextAutoNotes = snapshot.formatSummary();
          }
          // إذا كان الكرت بلا اسم شبكة ونجح فحصه وميزة اسم الشبكة مفعلة، نحفظ عليه اسم الشبكة الحالية تلقائياً
          if (useWifiMatching &&
              isAvailable &&
              target != null &&
              target.wifiName.trim().isEmpty &&
              effectiveWifi.isNotEmpty) {
            assignedWifi = effectiveWifi;
          }

          if (target?.id != null) {
            _cardCheckStates[target!.id!] = isAvailable
                ? CardAvailabilityCheckState.available
                : CardAvailabilityCheckState.unavailable;

            await _db.setCardAvailabilityAndAutoNotes(
              target.id!,
              isAvailable: isAvailable,
              autoNotes: nextAutoNotes,
              wifiName: assignedWifi,
            );

            final idx = _cards.indexWhere((c) => c.id == target.id);
            if (idx >= 0) {
              _cards[idx] = _cards[idx].copyWith(
                isAvailable: isAvailable,
                autoNotes: nextAutoNotes ?? _cards[idx].autoNotes,
                wifiName: assignedWifi ?? _cards[idx].wifiName,
              );
            }
          }

          summaryByNumber[cardNumber] = AvailabilityCheckItemSummary(
            cardId: target?.id,
            cardNumber: cardNumber,
            cardWifiName: assignedWifi ?? target?.wifiName ?? '',
            status: isAvailable
                ? AvailabilityCheckItemStatus.available
                : AvailabilityCheckItemStatus.unavailable,
            detail: isAvailable
                ? (nextAutoNotes ?? 'متاح وصالح للاستخدام')
                : 'غير متاح أو منتهي الصلاحية',
          );

          _batchCheckedCount++;
          notifyListeners();
        },
      );
      if (_isStoppingBatch || runId != _batchRunId) {
        stoppedManually = true;
      }
    } finally {
      if (runId == _batchRunId) {
        _finalizeBatchStateIfCurrent(runId);
        await loadCards();
      } else {
        stoppedManually = true;
        if (customEngine == null) {
          await NativeBridge.stopForegroundService();
        }
      }
    }

    final finalItems = targetCards.map((c) {
      return summaryByNumber[c.cardNumber] ??
          AvailabilityCheckItemSummary(
            cardId: c.id,
            cardNumber: c.cardNumber,
            cardWifiName: c.wifiName,
            status: AvailabilityCheckItemStatus.notChecked,
            detail: 'لم يُفحص (تم إيقاف الفحص قبل الوصول إليه)',
          );
    }).toList();

    return BatchAvailabilitySummary(
      currentWifiSsid: effectiveWifi,
      wasStopped: stoppedManually ||
          finalItems.any(
            (i) => i.status == AvailabilityCheckItemStatus.notChecked,
          ),
      items: finalItems,
    );
  }

  /// الاتصال وتسجيل الدخول بالكرت الآن (مع تحقق فعلي ثلاثي النتائج: نجاح / رفض / خطأ شبكة)
  Future<PortalLoginResult> loginAndConnectWithCard(
    CardModel card,
    SettingsModel config, {
    bool isAutoLogin = false,
    Dio? customDio,
    HunterBrowserController? customBrowser,
    String? currentWifiOverride,
  }) async {
    final result = await _portalSession.loginWithCardDetailed(
      cardNumber: card.cardNumber,
      config: config,
      customDio: customDio,
      customBrowser: customBrowser,
    );

    if (result.isSuccess) {
      if (card.id != null) {
        final effectiveWifi =
            (currentWifiOverride ?? _currentWifiSsid).trim();
        final assignedWifi = config.enableCardWifiName &&
                card.wifiName.trim().isEmpty &&
                effectiveWifi.isNotEmpty
            ? effectiveWifi
            : null;
        final baseNote =
            isAutoLogin ? 'تم الاتصال تلقائياً ✓' : 'متصل حالياً ✓';
        final snapText = result.portalSnapshot?.formatSummary() ?? '';
        final fullAutoNote =
            snapText.isNotEmpty ? '$baseNote • $snapText' : baseNote;

        await _db.setActiveConnectedCard(
          card.id!,
          autoNotes: fullAutoNote,
          wifiName: assignedWifi,
        );
      }
      await loadCards();
      return result;
    }

    if (result.isRejected) {
      if (card.id != null) {
        if (isAutoLogin) {
          await _db.setCardUsedStatus(card.id!, true);
          await _db.setCardAvailabilityAndAutoNotes(
            card.id!,
            isAvailable: false,
            autoNotes: 'منتهي/غير متاح (تخطي تلقائي) ❌',
          );
        } else {
          await _db.setCardAvailabilityAndAutoNotes(
            card.id!,
            isAvailable: false,
            autoNotes: 'غير متاح ❌',
          );
        }
      }
      await loadCards();
      return result;
    }

    // في حالة خطأ الشبكة أو عدم استلام رد قطعي: لا يتم المساس بحالة الكرت إطلاقاً!
    return result;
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
  /// مع التحقق من اتصال الواي فاي وتطابق اسم الشبكة وتجاوز الكروت المختلفة.
  Future<String?> triggerAutoLoginIfNeeded({
    required SettingsModel config,
    required bool isEngineRunning,
    bool forceAttempt = false,
    Dio? customDio,
    HunterBrowserController? customBrowser,
    String? currentWifiOverride,
    void Function(String logMsg)? onLog,
  }) async {
    // التحقق الصارم من الشروط الأساسية
    if (!config.autoLoginWithHuntedCards) return null;
    if (isEngineRunning) return null;
    final queue = unusedQueue;
    if (queue.isEmpty) return null;
    if (_isAutoLoggingIn) return null;

    // 1. التحقق من أن الجهاز متصل بشبكة واي فاي (إذا كان الواي فاي مغلقاً أو غير متصل، نتوقف فوراً)
    final bool wifiConnected;
    final String currentSsid;
    if (currentWifiOverride != null) {
      currentSsid = currentWifiOverride.trim();
      wifiConnected = currentSsid.isNotEmpty;
    } else {
      await refreshCurrentWifiSsid();
      wifiConnected = _wifiConnectionInfo.isWifiConnected;
      currentSsid = _wifiConnectionInfo.ssid.trim();
    }

    if (!wifiConnected) {
      _autoLoginStatus = 'توقف الاتصال التلقائي: الواي فاي مغلق أو غير متصل بشبكة';
      onLog?.call(
        '⏸ [الاتصال التلقائي]: الواي فاي مغلق أو الجهاز غير متصل بأي شبكة — إيقاف الاتصال التلقائي.',
      );
      notifyListeners();
      return null;
    }

    if (currentSsid.isEmpty) {
      onLog?.call(
        '⚠️ [الاتصال التلقائي]: الجهاز متصل بالواي فاي لكن تعذر قراءة اسم الشبكة (فعّل الموقع GPS لمطابقة الكروت المرتبطة بشبكة) — سيتم فحص الكروت غير المرتبطة بشبكة فقط.',
      );
    }

    // 2. فلترة رتل الكروت لتجاوز أي كرت يختلف اسم شبكته عن الشبكة الحالية (فقط عند تفعيل ميزة اسم الشبكة)
    final eligibleQueue = <CardModel>[];
    if (config.enableCardWifiName) {
      for (final card in queue) {
        if (_isSameWifi(card.wifiName, currentSsid)) {
          eligibleQueue.add(card);
        } else {
          final curLabel = currentSsid.isNotEmpty
              ? currentSsid
              : 'غير مقروءة (فعّل GPS)';
          onLog?.call(
            '⏭️ [الاتصال التلقائي]: تجاوز الكرت (${card.cardNumber}) لأن شبكته (${card.wifiName}) تختلف عن الشبكة الحالية ($curLabel).',
          );
        }
      }
    } else {
      eligibleQueue.addAll(queue);
    }

    if (eligibleQueue.isEmpty) {
      _autoLoginStatus = currentSsid.isNotEmpty
          ? 'لا توجد كروت غير مستخدمة مطابقة للشبكة الحالية ($currentSsid)'
          : 'فعّل الموقع (GPS) لمطابقة كروت الشبكة في الاتصال التلقائي';
      onLog?.call('ℹ️ [الاتصال التلقائي]: $_autoLoginStatus.');
      notifyListeners();
      return null;
    }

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
        '🔌 [الاتصال التلقائي]: تم رصد حاجة الشبكة ($currentSsid) لتسجيل الدخول — بدء الاتصال حسب ترتيب الأولوية (${eligibleQueue.length} كرت مطابق)...',
      );

      for (int i = 0; i < eligibleQueue.length; i++) {
        if (!config.autoLoginWithHuntedCards) break;

        // إعادة التحقق من بقاء الاتصال بالواي فاي قبل كل محاولة
        bool stillConnected;
        String liveSsid;
        if (currentWifiOverride != null) {
          liveSsid = currentWifiOverride.trim();
          stillConnected = liveSsid.isNotEmpty;
        } else {
          await refreshCurrentWifiSsid();
          stillConnected = _wifiConnectionInfo.isWifiConnected;
          liveSsid = _wifiConnectionInfo.ssid.trim();
        }
        if (!stillConnected) {
          _autoLoginStatus = 'توقف الاتصال التلقائي لانقطاع الواي فاي';
          onLog?.call(
            '⏸ [الاتصال التلقائي]: تم فصل الواي فاي — إيقاف المحاولات فوراً.',
          );
          break;
        }

        final card = eligibleQueue[i];
        _autoLoginStatus =
            'جاري الاتصال التلقائي بالكرت #${i + 1}: ${card.cardNumber}...';
        notifyListeners();

        onLog?.call(
          '  🔄 محاولة الاتصال التلقائي بالكرت #${i + 1}: ${card.cardNumber}...',
        );

        final loginResult = await loginAndConnectWithCard(
          card,
          config,
          isAutoLogin: true,
          customDio: customDio,
          customBrowser: customBrowser,
          currentWifiOverride: liveSsid,
        );

        if (loginResult.isSuccess) {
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
        } else if (loginResult.isNetworkError) {
          _autoLoginStatus = 'توقف الاتصال التلقائي: ${loginResult.message}';
          onLog?.call(
            '  ⚠️ [الاتصال التلقائي]: ${loginResult.message} — التوقف دون تغيير حالة الكرت (${card.cardNumber}).',
          );
          break;
        } else {
          onLog?.call(
            '  ❌ فشل الكرت (${card.cardNumber}) (${loginResult.message}) — الانتقال للكرت التالي في قائمة الأولوية...',
          );
        }
      }

      if (_autoLoginStatus.startsWith('جاري الاتصال')) {
        _autoLoginStatus = 'تعذر الاتصال: لم ينجح أي كرت من القائمة';
      }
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

      // تحويل الكرت المتصل حالياً إلى "مستخدم" وتحديث ملاحظته التلقائية (دون المساس بملاحظات المستخدم)
      await _db.setActiveConnectedCard(null);
      for (final c in _cards) {
        if (c.id != null &&
            (c.isCurrentlyConnected ||
                c.autoNotes.contains('متصل حالياً') ||
                c.autoNotes.contains('تم الاتصال تلقائياً'))) {
          await _db.updateCardAutoNotes(c.id!, 'تم تسجيل الخروج 🚪');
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
