import 'dart:async';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:networking/core/utils/platform_env.dart';
import 'package:networking/data/models/card_model.dart';
import 'package:networking/data/models/settings_model.dart';
import 'package:networking/data/models/tested_card_model.dart';
import 'package:networking/domain/engine/hunter_interfaces.dart';

/// إدارة التخزين وقاعدة البيانات المحلية باستخدام NoSQL Hive
class HiveHelper implements HunterDatabase {
  static final HiveHelper instance = HiveHelper._internal();
  HiveHelper._internal();

  static const String foundCardsBoxName = 'found_cards_box';
  static const String hunterStateBoxName = 'hunter_state_box';
  static const String settingsBoxName = 'settings_box';
  static const String testedCardsBoxName = 'tested_cards_box';
  static const String subscriptionBoxName = 'subscription_box';

  bool _isInitialized = false;

  late Box<CardModel> _foundCardsBox;
  late Box<dynamic> _hunterStateBox;
  late Box<dynamic> _settingsBox;
  late Box<TestedCardModel> _testedCardsBox;
  late Box<dynamic> _subscriptionBox;

  final Set<String> _testedNumbersCache = {};

  bool get isInitialized => _isInitialized;

  /// تهيئة Hive وتسجيل الـ Adapters وفتح الصناديق (Boxes)
  Future<void> init([String? customPath]) async {
    if (_isInitialized) return;

    if (customPath != null) {
      Hive.init(customPath);
    } else {
      try {
        await Hive.initFlutter();
      } catch (_) {
        final tempPath = PlatformEnv.createTempDirectorySync('hive_testing_');
        if (tempPath.isNotEmpty) {
          Hive.init(tempPath);
        }
      }
    }

    _registerAdapters();
    await _openBoxes();
    _populateCaches();

    _isInitialized = true;
  }

  void _registerAdapters() {
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(CardModelAdapter());
    }
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter(TestedCardModelAdapter());
    }
  }

  Future<void> _openBoxes() async {
    _foundCardsBox = await Hive.openBox<CardModel>(foundCardsBoxName);
    _hunterStateBox = await Hive.openBox<dynamic>(hunterStateBoxName);
    _settingsBox = await Hive.openBox<dynamic>(settingsBoxName);
    _testedCardsBox = await Hive.openBox<TestedCardModel>(testedCardsBoxName);
    _subscriptionBox = await Hive.openBox<dynamic>(subscriptionBoxName);
  }

  void _populateCaches() {
    _testedNumbersCache.clear();
    for (final card in _testedCardsBox.values) {
      if (card.cardNumber.isNotEmpty) {
        _testedNumbersCache.add(card.cardNumber);
      }
    }
  }

  Future<void> _ensureInitialized() async {
    if (!_isInitialized) {
      await init();
    }
  }

  // ===========================================================================
  // العمليات على الكروت المصطادة (Found Cards CRUD)
  // ===========================================================================

  @override
  Future<bool> saveFoundCard(
    String cardNumber,
    String loginUrl, {
    String notes = '',
    String wifiName = '',
  }) async {
    await _ensureInitialized();

    // التحقق من عدم التكرار
    final alreadyExists = _foundCardsBox.values.any((c) => c.cardNumber == cardNumber);
    if (alreadyExists) return false;

    try {
      final now = DateTime.now().toIso8601String().replaceAll('T', ' ').split('.').first;
      int maxPriority = 0;
      for (final existing in _foundCardsBox.values) {
        if (existing.priorityOrder > maxPriority) {
          maxPriority = existing.priorityOrder;
        }
      }
      final trimmedWifi = wifiName.trim();
      final card = CardModel(
        cardNumber: cardNumber,
        loginUrl: loginUrl,
        foundAt: now,
        isUsed: false,
        notes: notes,
        priorityOrder: _foundCardsBox.isEmpty ? 1 : maxPriority + 1,
        isAvailable: true,
        wifiName: trimmedWifi,
      );

      // box.add() لإدراج الكرت وتوليد مفتاح رقمي تلقائي
      final key = await _foundCardsBox.add(card);
      // تحديث الكائن لحفظ المفتاح كـ id
      await _foundCardsBox.put(key, card.copyWith(id: key));
      if (trimmedWifi.isNotEmpty) {
        await recordKnownWifiSsid(trimmedWifi);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// استيراد دفعة من الكروت مع الحفاظ على كامل بياناتها وتخطي المكررات تلقائياً
  Future<Map<String, int>> importCardsBatch(List<CardModel> cards) async {
    await _ensureInitialized();

    final existingNumbers = <String>{
      for (final c in _foundCardsBox.values) c.cardNumber.trim(),
    };

    int maxPriority = 0;
    for (final existing in _foundCardsBox.values) {
      if (existing.priorityOrder > maxPriority) {
        maxPriority = existing.priorityOrder;
      }
    }

    int inserted = 0;
    int skippedDuplicates = 0;

    for (final raw in cards) {
      final number = raw.cardNumber.trim();
      if (number.isEmpty) continue;

      if (existingNumbers.contains(number)) {
        skippedDuplicates++;
        continue;
      }

      maxPriority++;
      final cardToSave = CardModel(
        cardNumber: number,
        loginUrl: raw.loginUrl,
        foundAt: raw.foundAt,
        isUsed: raw.isUsed,
        notes: raw.notes,
        priorityOrder: maxPriority,
        isAvailable: raw.isAvailable,
        autoNotes: raw.autoNotes,
        wifiName: raw.wifiName.trim(),
      );

      final key = await _foundCardsBox.add(cardToSave);
      await _foundCardsBox.put(key, cardToSave.copyWith(id: key));
      existingNumbers.add(number);
      inserted++;
    }

    return {
      'inserted': inserted,
      'skippedDuplicates': skippedDuplicates,
    };
  }

  Future<List<CardModel>> getAllFoundCards() async {
    await _ensureInitialized();
    // قراءة البيانات من الـ Box وترتيبها من الأحدث للأقدم
    final list = _foundCardsBox.values.toList();
    return list.reversed.toList();
  }

  Future<bool> toggleCardUsed(int cardId) async {
    await _ensureInitialized();
    final card = _foundCardsBox.get(cardId);
    if (card != null) {
      final newStatus = !card.isUsed;
      // عند تبديل حالة الاستخدام يدوياً، يُلغى وسم "متصل الآن" إذا تحول لغير مستخدم
      await _foundCardsBox.put(
        cardId,
        card.copyWith(
          isUsed: newStatus,
          isCurrentlyConnected: newStatus ? card.isCurrentlyConnected : false,
        ),
      );
      return newStatus;
    }
    return false;
  }

  Future<void> setCardUsedStatus(int cardId, bool isUsed) async {
    await _ensureInitialized();
    final card = _foundCardsBox.get(cardId);
    if (card != null) {
      await _foundCardsBox.put(
        cardId,
        card.copyWith(
          isUsed: isUsed,
          isCurrentlyConnected: isUsed ? card.isCurrentlyConnected : false,
        ),
      );
    }
  }

  /// تعيين كرت كـ «متصل الآن» ذرياً: يحول أي كرت كان متصلاً سابقاً إلى «مستخدم» فقط،
  /// ويجعل الكرت المختار (إن وُجد) متصلاً حالياً ومستخدماً ومتاحاً.
  Future<void> setActiveConnectedCard(
    int? cardId, {
    String? autoNotes,
    String? wifiName,
  }) async {
    await _ensureInitialized();
    for (final key in _foundCardsBox.keys) {
      final existing = _foundCardsBox.get(key);
      if (existing != null &&
          existing.isCurrentlyConnected &&
          key != cardId) {
        final cleanedAuto = existing.autoNotes
            .replaceFirst('متصل حالياً ✓ • ', '')
            .replaceFirst('تم الاتصال تلقائياً ✓ • ', '')
            .replaceFirst('متصل حالياً ✓', '')
            .replaceFirst('تم الاتصال تلقائياً ✓', '')
            .trim();
        await _foundCardsBox.put(
          key,
          existing.copyWith(
            isCurrentlyConnected: false,
            isUsed: true,
            autoNotes: cleanedAuto,
          ),
        );
      }
    }
    if (cardId != null) {
      final target = _foundCardsBox.get(cardId);
      if (target != null) {
        await _foundCardsBox.put(
          cardId,
          target.copyWith(
            isCurrentlyConnected: true,
            isUsed: true,
            isAvailable: true,
            autoNotes: autoNotes ?? target.autoNotes,
            wifiName: wifiName ?? target.wifiName,
          ),
        );
        if (wifiName != null && wifiName.trim().isNotEmpty) {
          await recordKnownWifiSsid(wifiName.trim());
        }
      }
    }
  }

  Future<void> setCardAvailability(int cardId, bool? isAvailable) async {
    await _ensureInitialized();
    final card = _foundCardsBox.get(cardId);
    if (card != null) {
      await _foundCardsBox.put(cardId, card.copyWith(isAvailable: isAvailable));
    }
  }

  Future<void> updateCardNotes(int cardId, String notes) async {
    await _ensureInitialized();
    final card = _foundCardsBox.get(cardId);
    if (card != null) {
      await _foundCardsBox.put(cardId, card.copyWith(notes: notes));
    }
  }

  Future<void> updateCardAutoNotes(int cardId, String autoNotes) async {
    await _ensureInitialized();
    final card = _foundCardsBox.get(cardId);
    if (card != null) {
      await _foundCardsBox.put(cardId, card.copyWith(autoNotes: autoNotes));
    }
  }

  Future<void> setCardAvailabilityAndAutoNotes(
    int cardId, {
    required bool? isAvailable,
    String? autoNotes,
    String? wifiName,
  }) async {
    await _ensureInitialized();
    final card = _foundCardsBox.get(cardId);
    if (card != null) {
      await _foundCardsBox.put(
        cardId,
        card.copyWith(
          isAvailable: isAvailable,
          autoNotes: autoNotes ?? card.autoNotes,
          wifiName: wifiName ?? card.wifiName,
        ),
      );
      if (wifiName != null && wifiName.trim().isNotEmpty) {
        await recordKnownWifiSsid(wifiName.trim());
      }
    }
  }

  Future<void> updateCardWifiName(int cardId, String wifiName) async {
    await _ensureInitialized();
    final trimmed = wifiName.trim();
    final card = _foundCardsBox.get(cardId);
    if (card != null) {
      await _foundCardsBox.put(cardId, card.copyWith(wifiName: trimmed));
    }
    if (trimmed.isNotEmpty) {
      await recordKnownWifiSsid(trimmed);
    }
  }

  Future<void> updateCardsWifiNameBatch(
    List<int> cardIds,
    String wifiName,
  ) async {
    await _ensureInitialized();
    final trimmed = wifiName.trim();
    for (final id in cardIds) {
      final card = _foundCardsBox.get(id);
      if (card != null) {
        await _foundCardsBox.put(id, card.copyWith(wifiName: trimmed));
      }
    }
    if (trimmed.isNotEmpty) {
      await recordKnownWifiSsid(trimmed);
    }
  }

  Future<void> recordKnownWifiSsid(String ssid) async {
    final trimmed = ssid.trim();
    if (trimmed.isEmpty) return;
    await _ensureInitialized();
    final list = await getKnownWifiSsids();
    if (!list.contains(trimmed)) {
      list.insert(0, trimmed);
      await _hunterStateBox.put('known_wifi_ssids', list.join('\n'));
    }
  }

  Future<List<String>> getKnownWifiSsids() async {
    await _ensureInitialized();
    final raw = _hunterStateBox.get('known_wifi_ssids')?.toString() ?? '';
    if (raw.trim().isEmpty) return [];
    return raw
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
  }

  /// تحديث ترتيب أولوية الكروت في رتل الاتصال التلقائي
  Future<void> updateCardsPriorityOrder(List<int> orderedCardIds) async {
    await _ensureInitialized();
    for (int i = 0; i < orderedCardIds.length; i++) {
      final cardId = orderedCardIds[i];
      final card = _foundCardsBox.get(cardId);
      if (card != null) {
        await _foundCardsBox.put(cardId, card.copyWith(priorityOrder: i + 1));
      }
    }
  }

  Future<void> deleteCard(int cardId) async {
    await _ensureInitialized();
    // box.delete() لحذف الكرت بمفتاحه
    await _foundCardsBox.delete(cardId);
  }

  Future<void> clearAllCards() async {
    await _ensureInitialized();
    // box.clear() لمسح جميع الكروت
    await _foundCardsBox.clear();
  }

  // ===========================================================================
  // العمليات على حالة الفحص (Hunter State CRUD)
  // ===========================================================================

  @override
  Future<void> setState(String key, String value) async {
    await _ensureInitialized();
    // box.put() لحفظ القيمة
    await _hunterStateBox.put(key, value);
  }

  @override
  Future<String?> getState(String key, [String? defaultValue]) async {
    await _ensureInitialized();
    // box.get() لقراءة القيمة
    final val = _hunterStateBox.get(key, defaultValue: defaultValue);
    return val?.toString();
  }

  // ===========================================================================
  // العمليات على الإعدادات (Settings CRUD)
  // ===========================================================================

  Future<void> saveSettings(SettingsModel settings) async {
    await _ensureInitialized();
    final map = settings.toMap();
    for (final entry in map.entries) {
      await _settingsBox.put(entry.key, entry.value);
    }
  }

  Future<SettingsModel> loadSettings() async {
    await _ensureInitialized();
    final map = <String, String>{};
    for (final key in _settingsBox.keys) {
      final v = _settingsBox.get(key);
      if (v != null) {
        map[key.toString()] = v.toString();
      }
    }
    return SettingsModel.fromMap(map);
  }

  // ===========================================================================
  // العمليات على الكروت المختبرة (Tested Cards CRUD)
  // ===========================================================================

  @override
  Future<void> recordTestedCard({
    required String cardNumber,
    required String status,
    required String portalMessage,
    bool isLast = true,
  }) async {
    await _ensureInitialized();
    final now = DateTime.now().toIso8601String().replaceAll('T', ' ').split('.').first;

    if (isLast) {
      // إزالة علامة آخر مفحوص عن السجلات السابقة
      for (final key in _testedCardsBox.keys) {
        final item = _testedCardsBox.get(key);
        if (item != null && item.isLastTested) {
          await _testedCardsBox.put(key, item.copyWith(isLastTested: false));
        }
      }
    }

    final model = TestedCardModel(
      cardNumber: cardNumber,
      testedAt: now,
      status: status,
      portalMessage: portalMessage,
      isLastTested: isLast,
    );

    // box.add() لإضافة سجل الاختبار
    final key = await _testedCardsBox.add(model);
    // box.put() لتثبيت الـ id
    await _testedCardsBox.put(key, model.copyWith(id: key));
    _testedNumbersCache.add(cardNumber);

    if (isLast) {
      await setState('last_tested_number', cardNumber);
    }
  }

  Future<List<TestedCardModel>> getAllTestedCards({String? query}) async {
    await _ensureInitialized();
    var list = _testedCardsBox.values.toList().reversed.toList();
    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      list = list.where((c) =>
        c.cardNumber.toLowerCase().contains(q) ||
        c.portalMessage.toLowerCase().contains(q)
      ).toList();
    }
    return list;
  }

  @override
  Future<bool> isCardAlreadyTested(String cardNumber) async {
    await _ensureInitialized();
    return _testedNumbersCache.contains(cardNumber);
  }

  Future<TestedCardModel?> getLastTestedCard() async {
    await _ensureInitialized();
    final last = _testedCardsBox.values.where((c) => c.isLastTested).firstOrNull;
    if (last != null) return last;
    return _testedCardsBox.values.isNotEmpty ? _testedCardsBox.values.last : null;
  }

  Future<void> clearAllTestedCards() async {
    await _ensureInitialized();
    // box.clear() لمسح سجل الكروت المختبرة
    await _testedCardsBox.clear();
    _testedNumbersCache.clear();
  }

  // ===========================================================================
  // بيانات الاشتراك والأمان وحماية التوقيت (Subscription & Anti-Tamper)
  // ===========================================================================

  Future<void> saveSubscriptionData(Map<String, dynamic> data) async {
    await _ensureInitialized();
    for (final entry in data.entries) {
      await _subscriptionBox.put(entry.key, entry.value);
    }
  }

  dynamic getSubscriptionValue(String key, [dynamic defaultValue]) {
    if (!_isInitialized) return defaultValue;
    return _subscriptionBox.get(key, defaultValue: defaultValue);
  }

  Map<String, dynamic> getAllSubscriptionData() {
    if (!_isInitialized) return {};
    final map = <String, dynamic>{};
    for (final key in _subscriptionBox.keys) {
      map[key.toString()] = _subscriptionBox.get(key);
    }
    return map;
  }

  Future<void> clearSubscriptionData() async {
    await _ensureInitialized();
    await _subscriptionBox.clear();
  }

  int getHighestSeenTimestamp() {
    return (getSubscriptionValue('highest_seen_timestamp_ms', 0) as num).toInt();
  }

  Future<void> setHighestSeenTimestamp(int timestampMs) async {
    await _ensureInitialized();
    final current = getHighestSeenTimestamp();
    if (timestampMs > current) {
      await _subscriptionBox.put('highest_seen_timestamp_ms', timestampMs);
    }
  }

  int getHighestInstalledVersionCode() {
    return (getSubscriptionValue('highest_installed_version_code', 0) as num).toInt();
  }

  Future<void> recordInstalledVersionCode(int versionCode) async {
    await _ensureInitialized();
    final current = getHighestInstalledVersionCode();
    if (versionCode > current) {
      await _subscriptionBox.put('highest_installed_version_code', versionCode);
    }
  }

  // ===========================================================================
  // النسخ الاحتياطي الكامل والاستعادة لجميع صناديق Hive (Full Backup & Restore)
  // ===========================================================================

  /// تصدير كامل محتويات الصناديق الـ 5 في خريطة موحدة قابلة للتحويل إلى JSON
  Future<Map<String, dynamic>> exportFullBackupMap() async {
    await _ensureInitialized();

    final foundCards = <Map<String, dynamic>>[];
    for (final key in _foundCardsBox.keys) {
      final card = _foundCardsBox.get(key);
      if (card == null) continue;
      final effectiveCard = (key is int && card.id != key)
          ? card.copyWith(id: key)
          : card;
      foundCards.add(effectiveCard.toMap());
    }

    final testedCards = <Map<String, dynamic>>[];
    for (final key in _testedCardsBox.keys) {
      final card = _testedCardsBox.get(key);
      if (card == null) continue;
      final effectiveCard = (key is int && card.id != key)
          ? card.copyWith(id: key)
          : card;
      testedCards.add(effectiveCard.toMap());
    }

    final settingsMap = <String, dynamic>{};
    for (final key in _settingsBox.keys) {
      settingsMap[key.toString()] = _settingsBox.get(key);
    }

    final hunterStateMap = <String, dynamic>{};
    for (final key in _hunterStateBox.keys) {
      hunterStateMap[key.toString()] = _hunterStateBox.get(key);
    }

    final subscriptionMap = <String, dynamic>{};
    for (final key in _subscriptionBox.keys) {
      subscriptionMap[key.toString()] = _subscriptionBox.get(key);
    }

    return {
      foundCardsBoxName: foundCards,
      testedCardsBoxName: testedCards,
      settingsBoxName: settingsMap,
      hunterStateBoxName: hunterStateMap,
      subscriptionBoxName: subscriptionMap,
    };
  }

  /// استبدال كامل محتويات الصناديق الـ 5 من بيانات نسخة احتياطية مفحوصة
  Future<void> restoreFullBackupMap(Map<String, dynamic> boxesData) async {
    await _ensureInitialized();

    await _foundCardsBox.clear();
    await _testedCardsBox.clear();
    await _settingsBox.clear();
    await _hunterStateBox.clear();
    await _subscriptionBox.clear();

    final rawFound = boxesData[foundCardsBoxName];
    if (rawFound is List) {
      for (final item in rawFound) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final card = CardModel.fromMap(map);
        final id = card.id;
        if (id != null && id >= 0 && id <= 0xFFFFFFFF) {
          await _foundCardsBox.put(id, card.copyWith(id: id));
        } else {
          final key = await _foundCardsBox.add(card);
          await _foundCardsBox.put(key, card.copyWith(id: key));
        }
      }
    }

    final rawTested = boxesData[testedCardsBoxName];
    if (rawTested is List) {
      for (final item in rawTested) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final card = TestedCardModel.fromMap(map);
        final id = card.id;
        if (id != null && id >= 0 && id <= 0xFFFFFFFF) {
          await _testedCardsBox.put(id, card.copyWith(id: id));
        } else {
          final key = await _testedCardsBox.add(card);
          await _testedCardsBox.put(key, card.copyWith(id: key));
        }
      }
    }

    final rawSettings = boxesData[settingsBoxName];
    if (rawSettings is Map) {
      for (final entry in rawSettings.entries) {
        await _settingsBox.put(entry.key.toString(), entry.value);
      }
    }

    final rawHunterState = boxesData[hunterStateBoxName];
    if (rawHunterState is Map) {
      for (final entry in rawHunterState.entries) {
        await _hunterStateBox.put(entry.key.toString(), entry.value);
      }
    }

    final rawSubscription = boxesData[subscriptionBoxName];
    if (rawSubscription is Map) {
      for (final entry in rawSubscription.entries) {
        await _subscriptionBox.put(entry.key.toString(), entry.value);
      }
    }

    _populateCaches();
  }
}
