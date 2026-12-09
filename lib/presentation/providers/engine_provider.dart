import 'dart:async';
import 'package:flutter/foundation.dart';

import 'package:networking/core/constants/app_strings.dart';
import 'package:networking/core/services/subscription_service.dart';
import 'package:networking/core/utils/native_bridge.dart';
import 'package:networking/core/utils/sound_helper.dart';
import 'package:networking/data/datasources/database_helper.dart';
import 'package:networking/data/datasources/unban_service.dart';
import 'package:networking/domain/engine/hunter_engine.dart';
import 'package:networking/presentation/providers/cards_provider.dart';
import 'package:networking/presentation/providers/logs_provider.dart';
import 'package:networking/presentation/providers/settings_provider.dart';

class EngineProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;

  HunterEngine? _engine;
  LogsProvider? _logsProvider;
  CardsProvider? _cardsProvider;
  SettingsProvider? _settingsProvider;

  EngineStatus _status = EngineStatus.ready;
  String _statusText = AppStrings.statusReady;

  String _currentNumber = '-';
  int _totalAttempts = 0;
  int _foundCount = 0;
  int _unbanCount = 0;
  bool _isRootAvailable = false;

  String _huntingSsid = '';
  String _currentWifiSsid = '';
  String? _pendingPreviousSsid;
  String? _pendingNewSsid;

  EngineStatus get status => _status;
  String get statusText => _statusText;
  String get currentNumber => _currentNumber;
  int get totalAttempts => _totalAttempts;
  int get foundCount => _foundCount;
  int get unbanCount => _unbanCount;
  bool get isRunning =>
      _status == EngineStatus.running || (_engine?.isRunning ?? false);
  bool get isPaused =>
      _status == EngineStatus.paused || (_engine?.isPaused ?? false);
  bool get isStopping => _status == EngineStatus.stopping;
  bool get isRootAvailable => _isRootAvailable;
  String get huntingSsid => _huntingSsid;
  String get currentWifiSsid => _currentWifiSsid;
  String? get pendingPreviousSsid => _pendingPreviousSsid;
  String? get pendingNewSsid => _pendingNewSsid;
  bool get hasNetworkChangePrompt =>
      _pendingPreviousSsid != null && _pendingNewSsid != null;

  EngineProvider() {
    _checkRoot();
    _initWifiMonitor();
  }

  Future<void> _checkRoot() async {
    _isRootAvailable = await UnbanService.isRootAvailable();
    notifyListeners();
  }

  Future<void> _initWifiMonitor() async {
    _currentWifiSsid = await NativeBridge.getCurrentWifiSsid();
    if (_currentWifiSsid.isNotEmpty) {
      await _db.recordKnownWifiSsid(_currentWifiSsid);
      _cardsProvider?.setCurrentWifiSsid(_currentWifiSsid);
    }
    final savedSsid = await _db.getState('last_hunting_ssid');
    if (savedSsid != null && savedSsid.isNotEmpty) {
      _huntingSsid = savedSsid;
    }

    NativeBridge.setWifiNetworkChangeListener((newSsid) async {
      _currentWifiSsid = newSsid;
      if (newSsid.isNotEmpty) {
        await _db.recordKnownWifiSsid(newSsid);
      }
      _cardsProvider?.setCurrentWifiSsid(newSsid);
      if (_huntingSsid.isEmpty) {
        final stored = await _db.getState('last_hunting_ssid');
        if (stored != null && stored.isNotEmpty) {
          _huntingSsid = stored;
        }
      }

      // إذا كانت هناك شبكة مسجلة سابقاً وتغيرت الشبكة عن الشبكة التي بدأنا الاصطياد منها
      if (_huntingSsid.isNotEmpty &&
          newSsid.isNotEmpty &&
          newSsid != _huntingSsid) {
        // إيقاف مؤقت للفحص لحين قرار المستخدم
        if (isRunning && !isPaused) {
          pauseHunting();
        }

        _pendingPreviousSsid = _huntingSsid;
        _pendingNewSsid = newSsid;

        final alertMsg =
            'الشبكة الحالية المتصل بها هي: "$newSsid"\n'
            'والشبكة السابقة التي كان يجري الاصطياد منها هي: "$_huntingSsid"\n'
            'هل تريد المتابعة على الشبكة الجديدة؟';

        _logsProvider?.addLog('⚠️ [تنبيه تغير الشبكة]: تغيرت الشبكة من "$_huntingSsid" إلى "$newSsid". بانتظار قرارك للمتابعة.');

        // إطلاق صوت التنبيه والاهتزاز حسب إعدادات تنبيه الفشل/الحظر مع إشعار مستقل
        await SoundHelper.playAlert(
          isError: true,
          settings: _settingsProvider?.settings,
        );
        await NativeBridge.showAlertNotification(
          title: '📡 تنبيه: تغيرت شبكة الواي فاي!',
          body: alertMsg,
          isError: true,
          alertType: 'wifi',
          playSound: false,
        );

        notifyListeners();
      } else {
        notifyListeners();
      }
    });

    // الاستماع الفوري لإشعارات نظام أندرويد (Captive Portal / Sign in to Wi-Fi network)
    NativeBridge.setCaptivePortalListener((ssid, isCaptive) async {
      if (isRunning) return;
      final settings = _settingsProvider?.settings;
      if (settings == null || !settings.autoLoginWithHuntedCards) return;
      if (_cardsProvider == null || _cardsProvider!.unusedCount == 0) return;

      await _cardsProvider!.triggerAutoLoginIfNeeded(
        config: settings,
        isEngineRunning: isRunning,
        forceAttempt: isCaptive,
        onLog: (msg) => _logsProvider?.addLog(msg),
      );
    });

    _startAutoLoginPeriodicMonitor();
  }

  Timer? _autoLoginTimer;

  void _startAutoLoginPeriodicMonitor() {
    if (kIsWeb ||
        const bool.fromEnvironment('FLUTTER_TEST', defaultValue: false)) {
      return;
    }
    _autoLoginTimer?.cancel();
    _autoLoginTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (isRunning) return;
      final settings = _settingsProvider?.settings;
      if (settings == null || !settings.autoLoginWithHuntedCards) return;
      if (_cardsProvider == null || _cardsProvider!.unusedCount == 0) return;

      await _cardsProvider!.triggerAutoLoginIfNeeded(
        config: settings,
        isEngineRunning: isRunning,
        onLog: (msg) => _logsProvider?.addLog(msg),
      );
    });
  }

  @override
  void dispose() {
    _autoLoginTimer?.cancel();
    super.dispose();
  }

  /// موافقة المستخدم على المتابعة في الشبكة الجديدة
  Future<void> confirmContinueOnNewNetwork() async {
    if (_pendingNewSsid != null && _pendingNewSsid!.isNotEmpty) {
      _huntingSsid = _pendingNewSsid!;
      await _db.setState('last_hunting_ssid', _huntingSsid);
      _logsProvider?.addLog('✅ تمت الموافقة على متابعة الفحص والاصطياد على الشبكة الجديدة: "$_huntingSsid"');
    }
    _pendingPreviousSsid = null;
    _pendingNewSsid = null;
    if (isRunning && isPaused) {
      resumeHunting();
    }
    notifyListeners();
  }

  /// رفض المتابعة على الشبكة الجديدة وإيقاف الفحص أو فتح إعدادات الواي فاي للعودة للشبكة السابقة
  Future<void> cancelOnNetworkChange({bool openWifi = false}) async {
    final prev = _pendingPreviousSsid ?? _huntingSsid;
    _pendingPreviousSsid = null;
    _pendingNewSsid = null;
    _logsProvider?.addLog('🛑 تم إيقاف المتابعة بسبب تغير الشبكة. الشبكة المستهدفة: "$prev"');
    if (openWifi) {
      await NativeBridge.openWifiSettings();
    } else {
      stopHunting();
    }
    notifyListeners();
  }

  String _latestLogLine = 'جاري تهيئة الفحص...';

  void _syncLiveForegroundNotification() {
    if (!isRunning) return;
    final title = 'Network Hunter • $_statusText';
    final body =
        'الكرت الحالي: $_currentNumber | المحاولات: $_totalAttempts | المكتشفة: $_foundCount\n'
        'آخر عملية: $_latestLogLine';
    final subText = 'فك الحظر: $_unbanCount';
    NativeBridge.updateForegroundNotification(
      title: title,
      body: body,
      subText: subText,
    );
  }

  void initDependencies({
    required LogsProvider logs,
    required CardsProvider cards,
    required SettingsProvider settings,
  }) {
    _logsProvider = logs;
    _cardsProvider = cards;
    _settingsProvider = settings;

    _engine = HunterEngine(
      db: _db,
      enforceQuota: true,
      onLog: (msg) {
        _logsProvider?.addLog(msg);
        _latestLogLine = msg.trim();
        _syncLiveForegroundNotification();

        // إذا حدث تنبيه صوتي لتعثر مستمر أو خلل حرج، نطلق إشعاراً مستقلاً
        if (msg.contains('🔔 تنبيه صوتي:')) {
          NativeBridge.showAlertNotification(
            title: '⚠️ تنبيه خلل / تعثر في الفحص!',
            body: msg.trim(),
            isError: true,
            alertType: 'error',
            playSound: false,
          );
        } else if (msg.contains('⛔ توقفت العملية')) {
          SoundHelper.playAlert(
            isError: true,
            settings: _settingsProvider?.settings,
          );
          NativeBridge.showAlertNotification(
            title: '⚠️ تنبيه خلل / تعثر في الفحص!',
            body: msg.trim(),
            isError: true,
            alertType: 'error',
            playSound: false,
          );
        }
      },
      onStats: (curNum, attempts, found, unbans) {
        _currentNumber = curNum;
        _totalAttempts = attempts;
        _foundCount = found;
        _unbanCount = unbans;
        _syncLiveForegroundNotification();
        notifyListeners();
      },
      onFound: (cardNumber, loginUrl) {
        _cardsProvider?.loadCards();
        // إشعار مستقل منفصل عند اصطياد كرت صحيح (الصوت والاهتزاز يشغلهما المحرك حسب الإعدادات)
        NativeBridge.showAlertNotification(
          title: '🎉 تم اصطياد كرت شبكة صحيح بنجاح!',
          body: 'رقم الكرت المكتشف: $cardNumber\nالرابط: $loginUrl',
          isError: false,
          alertType: 'success',
          playSound: false,
        );
      },
      onCardTested: (cardNumber, status, portalMessage) {
        _cardsProvider?.onTestedCardRecorded(
          cardNumber: cardNumber,
          status: status,
          portalMessage: portalMessage,
        );
      },
      onStatusChange: (status, message) {
        _status = status;
        _statusText = message;
        _syncLiveForegroundNotification();
        notifyListeners();
      },
      onFinished: () {
        _status = _engine?.status ?? EngineStatus.ready;
        _statusText = _engine?.statusMessage ?? AppStrings.statusReady;
        NativeBridge.setKeepScreenOn(false);
        NativeBridge.stopForegroundService();
        notifyListeners();
      },
    );
    _engine!.configProvider = () => _settingsProvider!.settings;
    _engine!.wifiNameProvider = () =>
        _currentWifiSsid.isNotEmpty ? _currentWifiSsid : _huntingSsid;
    if (_currentWifiSsid.isNotEmpty) {
      _cardsProvider?.setCurrentWifiSsid(_currentWifiSsid);
    }
  }

  Future<void> startHunting() async {
    if (_settingsProvider == null) return;
    if (isRunning) return;
    if (_cardsProvider?.isCheckingBatch == true) {
      const msg = 'يرجى إيقاف فحص توافر الكروت أولاً قبل بدء التشغيل';
      _logsProvider?.addLog('⚠️ $msg');
      _statusText = msg;
      notifyListeners();
      return;
    }

    // التحقق الصارم من حالة الاشتراك وسقف الكروت وسلامة التوقيت قبل البدء
    final (canHunt, huntReason) = SubscriptionService.instance.canHunt();
    if (!canHunt) {
      final msg = huntReason ?? 'غير مصرح بالاصطياد حالياً';
      _logsProvider?.addLog('🚫 [تنبيه أمني]: $msg');
      SoundHelper.playAlert(
        isError: true,
        settings: _settingsProvider?.settings,
      );
      NativeBridge.showAlertNotification(
        title: 'تنبيه الاشتراك والقيود',
        body: msg,
        isError: true,
        playSound: false,
      );
      _statusText = msg;
      notifyListeners();
      return;
    }

    // التأكد من استثناء البطارية ليعمل في الخلفية بلا انقطاع
    final ignoringBattery = await NativeBridge.isIgnoringBatteryOptimizations();
    if (!ignoringBattery) {
      await NativeBridge.requestIgnoreBatteryOptimizations();
    }

    // حفظ اسم الشبكة الحالية التي بدأ منها الاصطياد
    final currentSsid = await NativeBridge.getCurrentWifiSsid();
    if (currentSsid.isNotEmpty) {
      _huntingSsid = currentSsid;
      _currentWifiSsid = currentSsid;
      await _db.setState('last_hunting_ssid', currentSsid);
      _logsProvider?.addLog('📡 الشبكة المستهدفة للفحص والاصطياد: "$currentSsid"');
    }

    await NativeBridge.setKeepScreenOn(true);

    final settings = _settingsProvider!.settings;

    _status = EngineStatus.running;
    _statusText = AppStrings.statusRunning;
    notifyListeners();

    // تشغيل خدمة الخلفية الأصلية في أندرويد لحجز WakeLock وإبقاء المعالج والواي فاي نشطين
    await NativeBridge.startForegroundService(
      title: 'Network Hunter • قيد الفحص والاصطياد 🚀',
      body: 'الكرت الحالي: $_currentNumber | المحاولات: $_totalAttempts | المكتشفة: $_foundCount',
      subText: _huntingSsid.isNotEmpty ? 'الشبكة: $_huntingSsid' : null,
    );

    try {
      await _engine?.start(settings);
    } catch (e) {
      _logsProvider?.addLog('❌ حدث خطأ أثناء الفحص: $e');
    } finally {
      await NativeBridge.setKeepScreenOn(false);
      await NativeBridge.stopForegroundService();
      _status = EngineStatus.ready;
      _statusText = AppStrings.statusReady;
      notifyListeners();
    }
  }

  void pauseHunting() {
    _status = EngineStatus.paused;
    _statusText = AppStrings.statusPaused;
    _engine?.pause();
    _syncLiveForegroundNotification();
    notifyListeners();
  }

  void resumeHunting() {
    _status = EngineStatus.running;
    _statusText = AppStrings.statusRunning;
    _engine?.resume();
    _syncLiveForegroundNotification();
    notifyListeners();
  }

  void stopHunting() {
    final wasStopping = _status == EngineStatus.stopping;
    _status = EngineStatus.stopping;
    _statusText = AppStrings.statusStopping;
    notifyListeners();

    _engine?.stop(force: wasStopping);
    NativeBridge.setKeepScreenOn(false);
    NativeBridge.stopForegroundService();

    // قاطع أمان إجباري لإعادة الواجهة إلى حالة الاستعداد إذا تأخر إغلاق الحلقة
    Timer(const Duration(milliseconds: 1500), () {
      if (_status == EngineStatus.stopping) {
        _status = EngineStatus.ready;
        _statusText = AppStrings.statusReady;
        notifyListeners();
      }
    });
  }

  Future<void> manualUnban() async {
    // حفظ اسم الشبكة الحالية قبل بدء فك الحظر لمقارنتها بعد إعادة الاتصال
    final currentSsid = await NativeBridge.getCurrentWifiSsid();
    if (currentSsid.isNotEmpty) {
      _huntingSsid = currentSsid;
      _currentWifiSsid = currentSsid;
      await _db.setState('last_hunting_ssid', currentSsid);
      _logsProvider?.addLog('📡 حفظ اسم الشبكة قبل فك الحظر: "$currentSsid"');
    }

    _status = EngineStatus.unbanning;
    _statusText = AppStrings.statusUnbanning;
    notifyListeners();

    _logsProvider?.addLog('🔓 بدء تنفيذ فك الحظر يدوياً الآن...');
    final res = await UnbanService.performUnban(
      log: (m) => _logsProvider?.addLog(m),
    );

    if (res['success'] == true) {
      _unbanCount++;
      _status = EngineStatus.ready;
      _statusText = AppStrings.statusReady;
      notifyListeners();
    } else {
      // للمستخدم بدون روت، ننتظر قيامه بتبديل الواي فاي أو العودة للتطبيق
      _statusText = 'بانتظار تجديد الاتصال بالشبكة... 🔄';
      notifyListeners();
    }
  }

  /// تسجيل الخروج الفوري من أي كرت متصل ومسح كافة الكوكيز والكاش
  Future<bool> manualLogoutAndPurge() async {
    if (_settingsProvider == null || _cardsProvider == null) return false;

    try {
      if (_engine?.browserController != null) {
        try {
          await _engine!.browserController!.executeLogout();
        } catch (_) {}
        await _engine!.browserController!.clearCookies();
        await _engine!.browserController!.clearLocalStorage();
        await _engine!.browserController!.clearCache();
      }
    } catch (_) {}

    final ok = await _cardsProvider!.logoutAndClearCacheAndCookies(
      _settingsProvider!.settings,
      onLog: (m) => _logsProvider?.addLog(m),
    );
    return ok;
  }
}
