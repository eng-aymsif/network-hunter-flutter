import 'package:dio/dio.dart';
import 'package:networking/core/utils/native_bridge.dart';
import 'package:networking/core/utils/platform_env.dart';
import 'package:networking/data/models/settings_model.dart';
import 'package:networking/domain/engine/hunter_adapters.dart';
import 'package:networking/domain/engine/hunter_interfaces.dart';

/// Strict 3-way outcome for captive-portal login attempts.
enum PortalLoginOutcome {
  /// Confirmed active portal session (reached /status or verified status DOM).
  success,

  /// Definitive portal rejection (invalid, expired, already used, or returned to clean login form).
  rejected,

  /// Network disconnected, portal unreachable, timeout, or ambiguous response (do NOT mutate card state).
  networkError,
}

class PortalLoginResult {
  final PortalLoginOutcome outcome;
  final String message;
  final CardPortalSnapshot? portalSnapshot;

  const PortalLoginResult({
    required this.outcome,
    required this.message,
    this.portalSnapshot,
  });

  bool get isSuccess => outcome == PortalLoginOutcome.success;
  bool get isRejected => outcome == PortalLoginOutcome.rejected;
  bool get isNetworkError => outcome == PortalLoginOutcome.networkError;
}

/// Handles direct captive-portal HTTP & WebView session operations:
/// card login (with strict verification and automatic previous-session logout),
/// captive-portal detection, and full logout + browser/cache/cookie purge.
class PortalSessionService {
  const PortalSessionService();

  Dio _createDio(int timeoutMs) {
    return Dio(
      BaseOptions(
        connectTimeout: Duration(milliseconds: timeoutMs),
        receiveTimeout: Duration(milliseconds: timeoutMs),
        sendTimeout: Duration(milliseconds: timeoutMs),
        validateStatus: (status) => status != null && status < 500,
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        },
      ),
    );
  }

  /// Strict check whether an HTML/text response confirms an ACTIVE logged-in status session.
  /// Intentionally excludes loose words like "welcome", "مرحباً", "logout", or "connected"
  /// that frequently appear on MikroTik login/error pages and cause false positives.
  bool isSuccessBody(String body) {
    final lower = body.toLowerCase();
    const strictStatusIndicators = [
      'you are logged in',
      'session active',
      'bytes up',
      'bytes down',
      'session time',
      'الوقت المتبقي',
      'التحميل المتبقي',
      'الرصيد المتبقي',
      'اضغط هنا لتسجيل الخروج',
    ];
    return strictStatusIndicators.any(lower.contains);
  }

  bool _isStatusUrl(String url, String portalUrl) {
    if (url.isEmpty) return false;
    try {
      final uri = Uri.parse(url);
      final safePortal = portalUrl.contains('://')
          ? portalUrl
          : 'http://$portalUrl';
      final portalUri = Uri.parse(safePortal);
      if (uri.host.isEmpty ||
          portalUri.host.isEmpty ||
          uri.host.toLowerCase() != portalUri.host.toLowerCase()) {
        return false;
      }
      return uri.pathSegments.any(
        (segment) => segment.toLowerCase() == 'status',
      );
    } catch (_) {
      return false;
    }
  }

  bool _isLoginUrl(String url, String portalUrl) {
    if (url.isEmpty) return false;
    try {
      final uri = Uri.parse(url);
      final safePortal = portalUrl.contains('://')
          ? portalUrl
          : 'http://$portalUrl';
      final portalUri = Uri.parse(safePortal);
      if (uri.host.isEmpty ||
          portalUri.host.isEmpty ||
          uri.host.toLowerCase() != portalUri.host.toLowerCase()) {
        return false;
      }
      final path = uri.path.toLowerCase();
      return path.isEmpty || path == '/' || path.contains('login');
    } catch (_) {
      return false;
    }
  }

  Future<bool> _canReachPortal(String targetUrl) async {
    try {
      final safeUrl = targetUrl.contains('://')
          ? targetUrl
          : 'http://$targetUrl';
      final uri = Uri.parse(safeUrl);
      final host = uri.host;
      final port = uri.hasPort && uri.port != 0
          ? uri.port
          : (uri.scheme == 'https' ? 443 : 80);
      if (host.isEmpty) return false;
      return await PlatformEnv.probePort(
        host,
        port,
        timeout: const Duration(seconds: 3),
      );
    } catch (_) {
      return false;
    }
  }

  /// Builds the form-urlencoded payload for captive portal login.
  Map<String, dynamic> buildLoginPayload({
    required String cardNumber,
    required SettingsModel config,
  }) {
    final data = <String, dynamic>{
      config.usernameField: cardNumber,
    };
    if (config.customPassword.isNotEmpty) {
      data[config.passwordField] = config.customPassword;
    }
    if (config.enableConnectionSpeed &&
        config.connectionSpeedValue.trim().isNotEmpty) {
      final effectiveSpeed = config.connectionSpeedValue.trim();
      final speedFieldName = config.speedField.trim().isNotEmpty
          ? config.speedField.trim()
          : SettingsModel.defaultSpeedField;
      data[speedFieldName] = effectiveSpeed;
      if (speedFieldName.toLowerCase() != 'domain') {
        data['domain'] = effectiveSpeed;
      }
    }
    return data;
  }

  /// Backward-compatible boolean wrapper around [loginWithCardDetailed].
  Future<bool> loginWithCard({
    required String cardNumber,
    required SettingsModel config,
    Dio? customDio,
  }) async {
    final result = await loginWithCardDetailed(
      cardNumber: cardNumber,
      config: config,
      customDio: customDio,
    );
    return result.isSuccess;
  }

  /// Submits a card login request with strict 3-way verification:
  /// - `success`: confirmed active session on `/status` (plus optional remaining time/data).
  /// - `rejected`: definitive portal rejection (invalid / expired / already used / returned to login form).
  /// - `networkError`: offline / unreachable / timeout / ambiguous response (never mutates card state).
  Future<PortalLoginResult> loginWithCardDetailed({
    required String cardNumber,
    required SettingsModel config,
    Dio? customDio,
    HunterBrowserController? customBrowser,
  }) async {
    final baseUrl = config.url.replaceAll(RegExp(r'/+$'), '');
    final loginUrl = '$baseUrl${config.loginPath}';
    final logoutUrl = '$baseUrl${config.logoutPath}';

    // 1. Connectivity probe (skip when customDio or customBrowser is injected for tests)
    if (customDio == null && customBrowser == null) {
      final reachable = await _canReachPortal(loginUrl);
      if (!reachable) {
        return const PortalLoginResult(
          outcome: PortalLoginOutcome.networkError,
          message: 'تعذر الوصول لبوابة الشبكة — تأكد من اتصالك بالواي فاي',
        );
      }
    }

    if ((config.useWebView && customDio == null) || customBrowser != null) {
      final webViewResult = await _loginWithWebView(
        cardNumber: cardNumber,
        config: config,
        loginUrl: loginUrl,
        logoutUrl: logoutUrl,
        customBrowser: customBrowser,
      );
      if (webViewResult != null) {
        return webViewResult;
      }
    }

    return _loginWithHttp(
      cardNumber: cardNumber,
      config: config,
      loginUrl: loginUrl,
      logoutUrl: logoutUrl,
      customDio: customDio,
    );
  }

  Future<PortalLoginResult> _loginWithHttp({
    required String cardNumber,
    required SettingsModel config,
    required String loginUrl,
    required String logoutUrl,
    Dio? customDio,
  }) async {
    final dio = customDio ?? _createDio(config.navTimeout);
    final data = buildLoginPayload(cardNumber: cardNumber, config: config);

    try {
      // If a previous session is active (only check when not using a minimal mock dio
      // or handle gracefully if GET /status fails)
      if (customDio == null) {
        try {
          final preCheck = await dio.get(
            loginUrl,
            options: Options(followRedirects: false),
          );
          final preLoc = preCheck.headers.value('location') ?? '';
          final preBody = preCheck.data.toString();
          if (_isStatusUrl(preLoc, loginUrl) || isSuccessBody(preBody)) {
            await dio.get(logoutUrl, options: Options(followRedirects: true));
            await dio.get(
              logoutUrl.contains('?')
                  ? '$logoutUrl&erase-cookie=1'
                  : '$logoutUrl?erase-cookie=1',
              options: Options(followRedirects: true),
            );
          }
        } catch (_) {}
      }

      final response = await dio.post(
        loginUrl,
        data: data,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          followRedirects: false,
        ),
      );

      final statusCode = response.statusCode ?? 0;
      final body = response.data.toString();
      final location = response.headers.value('location') ?? '';

      if (statusCode == 302 || statusCode == 303 || statusCode == 301) {
        if (location.isNotEmpty) {
          final resolved = Uri.parse(loginUrl).resolve(location).toString();
          if (_isStatusUrl(resolved, loginUrl)) {
            CardPortalSnapshot? snap;
            if (customDio == null) {
              try {
                final statusRes = await dio.get(resolved);
                snap = CardPortalSnapshot.tryParseFromText(
                  statusRes.data.toString(),
                );
              } catch (_) {}
            }
            return PortalLoginResult(
              outcome: PortalLoginOutcome.success,
              message: 'تم الاتصال وتسجيل الدخول بنجاح',
              portalSnapshot: snap,
            );
          }
          if (_isLoginUrl(resolved, loginUrl)) {
            return const PortalLoginResult(
              outcome: PortalLoginOutcome.rejected,
              message: 'الكرت غير صالح أو منتهي الصلاحية أو مستخدم حالياً',
            );
          }
        }
        return const PortalLoginResult(
          outcome: PortalLoginOutcome.networkError,
          message: 'استجابة إعادة توجيه غير محسومة من بوابة الشبكة',
        );
      }

      if (statusCode == 200) {
        if (_isRejectionText(body)) {
          return const PortalLoginResult(
            outcome: PortalLoginOutcome.rejected,
            message: 'رفضت بوابة الشبكة الكرت (منتهي الصلاحية أو غير صالح)',
          );
        }
        if (isSuccessBody(body)) {
          return PortalLoginResult(
            outcome: PortalLoginOutcome.success,
            message: 'تم الاتصال وتسجيل الدخول بنجاح',
            portalSnapshot: CardPortalSnapshot.tryParseFromText(body),
          );
        }
        final lower = body.toLowerCase();
        if (lower.contains('name="${config.usernameField.toLowerCase()}"') ||
            lower.contains("name='${config.usernameField.toLowerCase()}'") ||
            lower.contains('<input')) {
          return const PortalLoginResult(
            outcome: PortalLoginOutcome.rejected,
            message: 'عادت البوابة لصفحة الدخول — الكرت غير متاح أو منتهي الصلاحية',
          );
        }
        return const PortalLoginResult(
          outcome: PortalLoginOutcome.networkError,
          message: 'استجابة غير واضحة من بوابة الشبكة',
        );
      }

      return PortalLoginResult(
        outcome: PortalLoginOutcome.networkError,
        message: 'تعذر الاتصال ببوابة الشبكة (رمز الاستجابة: $statusCode)',
      );
    } on DioException catch (e) {
      return PortalLoginResult(
        outcome: PortalLoginOutcome.networkError,
        message: e.type == DioExceptionType.connectionTimeout ||
                e.type == DioExceptionType.receiveTimeout ||
                e.type == DioExceptionType.sendTimeout
            ? 'انتهت مهلة الاتصال ببوابة الشبكة'
            : 'انقطع الاتصال أو تعذر الوصول لبوابة الشبكة',
      );
    } catch (_) {
      return const PortalLoginResult(
        outcome: PortalLoginOutcome.networkError,
        message: 'حدث خطأ في الاتصال ببوابة الشبكة',
      );
    }
  }

  /// Performs interactive WebView login with strict verification and automatic
  /// logout of any pre-existing active session before attempting the chosen card.
  Future<PortalLoginResult?> _loginWithWebView({
    required String cardNumber,
    required SettingsModel config,
    required String loginUrl,
    required String logoutUrl,
    HunterBrowserController? customBrowser,
  }) async {
    final browser = customBrowser ?? createPlatformBrowserController();
    if (browser == null) return null;

    try {
      await browser.init();
      await browser.loadUrl(loginUrl);

      DomInspectionResult dom = const DomInspectionResult(isReady: false);
      for (int i = 0; i < 12; i++) {
        await Future.delayed(const Duration(milliseconds: 350));
        dom = await browser.inspectLoginPage(
          expectedField: config.usernameField,
        );
        if (dom.isOfflinePage) {
          return const PortalLoginResult(
            outcome: PortalLoginOutcome.networkError,
            message: 'لا يوجد اتصال ببوابة الشبكة (صفحة عدم الاتصال)',
          );
        }
        // إذا كانت هناك جلسة سابقة نشطة على /status، نُسجّل الخروج منها أولاً!
        if (dom.isStatusPage) {
          await browser.executeLogout();
          await Future.delayed(const Duration(milliseconds: 500));
          await browser.loadUrl(
            logoutUrl.contains('?')
                ? '$logoutUrl&erase-cookie=1'
                : '$logoutUrl?erase-cookie=1',
          );
          await Future.delayed(const Duration(milliseconds: 400));
          await browser.clearCookies();
          await browser.clearLocalStorage();
          await browser.clearCache();
          await browser.loadUrl(loginUrl);
          continue;
        }
        if (dom.isReady) break;
      }

      if (!dom.isReady) {
        return const PortalLoginResult(
          outcome: PortalLoginOutcome.networkError,
          message: 'تعذر تحميل صفحة تسجيل الدخول من بوابة الشبكة',
        );
      }

      final speedFieldName = config.speedField.trim().isNotEmpty
          ? config.speedField.trim()
          : SettingsModel.defaultSpeedField;
      final effectiveSpeed =
          config.enableConnectionSpeed ? config.connectionSpeedValue.trim() : '';

      browser.clearLastAlert();
      final submitted = await browser.submitCredentials(
        username: cardNumber,
        password: config.customPassword,
        usernameField: config.usernameField,
        passwordField: config.passwordField,
        speedField: speedFieldName,
        speedValue: effectiveSpeed,
        injectSaleem: config.injectSaleem,
        injectSaveUsername: config.injectSaveUsername,
        usePopupSubmit: config.usePopupSubmit,
      );
      if (!submitted) {
        return const PortalLoginResult(
          outcome: PortalLoginOutcome.networkError,
          message: 'تعذر إرسال بيانات الكرت إلى نموذج البوابة',
        );
      }

      final waitMs =
          ((config.postNavWait > 0 ? config.postNavWait : 5.0) * 1000)
              .clamp(3500, 12000)
              .toInt();
      final deadline = DateTime.now().add(Duration(milliseconds: waitMs));

      await Future.delayed(const Duration(milliseconds: 600));
      while (DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(milliseconds: 300));
        final curUrl = await browser.currentUrl();

        // 1. النجاح المؤكد عبر الرابط /status
        if (_isStatusUrl(curUrl, loginUrl)) {
          final snap = await browser.extractPortalSnapshot();
          return PortalLoginResult(
            outcome: PortalLoginOutcome.success,
            message: 'تم الاتصال وتسجيل الدخول بنجاح',
            portalSnapshot: snap,
          );
        }

        final checkDom = await browser.inspectLoginPage(
          expectedField: config.usernameField,
        );
        if (checkDom.isOfflinePage) {
          return const PortalLoginResult(
            outcome: PortalLoginOutcome.networkError,
            message: 'انقطع الاتصال بالشبكة أثناء محاولة تسجيل الدخول',
          );
        }
        if (checkDom.isStatusPage && _isStatusUrl(checkDom.url, loginUrl)) {
          final snap = await browser.extractPortalSnapshot();
          return PortalLoginResult(
            outcome: PortalLoginOutcome.success,
            message: 'تم الاتصال وتسجيل الدخول بنجاح',
            portalSnapshot: snap,
          );
        }

        final alertMsg = browser.lastAlertMessage ?? '';
        final bodyText = (await browser.runJavaScriptReturningResult(
          '(document.body ? document.body.innerText : "") + " " + (document.title || "")',
        )).toString();
        final combined = '$bodyText $alertMsg';

        // 2. فحص الرفض الصريح أولاً (قبل فحص النصوص)
        if (_isRejectionText(combined)) {
          return PortalLoginResult(
            outcome: PortalLoginOutcome.rejected,
            message: alertMsg.trim().isNotEmpty
                ? alertMsg.trim()
                : 'رفضت البوابة الكرت (منتهي الصلاحية أو غير صالح أو مستخدم)',
          );
        }

        // 3. فحص مؤشرات جلسة status الصارمة فقط
        if (isSuccessBody(combined)) {
          final snap = await browser.extractPortalSnapshot() ??
              CardPortalSnapshot.tryParseFromText(bodyText);
          return PortalLoginResult(
            outcome: PortalLoginOutcome.success,
            message: 'تم الاتصال وتسجيل الدخول بنجاح',
            portalSnapshot: snap,
          );
        }

        // 4. إذا أعادت البوابة تحميل نموذج الدخول فارغاً بعد الإرسال -> رفض قطعي
        if (_isLoginUrl(curUrl, loginUrl) &&
            checkDom.isReady &&
            checkDom.hasUsernameInput &&
            checkDom.hasSubmitButton) {
          return const PortalLoginResult(
            outcome: PortalLoginOutcome.rejected,
            message: 'عادت البوابة لصفحة الدخول — الكرت منتهي أو غير متاح',
          );
        }
      }

      return const PortalLoginResult(
        outcome: PortalLoginOutcome.networkError,
        message: 'انتهت مهلة الانتظار دون استلام رد قطعي من بوابة الشبكة',
      );
    } catch (_) {
      return const PortalLoginResult(
        outcome: PortalLoginOutcome.networkError,
        message: 'حدث خطأ أثناء التواصل مع بوابة الشبكة',
      );
    } finally {
      browser.dispose();
    }
  }

  bool _isRejectionText(String text) {
    final lower = text.toLowerCase();
    return lower.contains('invalid') ||
        lower.contains('wrong password') ||
        lower.contains('user not found') ||
        lower.contains('unknown user') ||
        lower.contains('already logged in') ||
        lower.contains('no more sessions') ||
        lower.contains('expired') ||
        lower.contains('غير صحيح') ||
        lower.contains('غير صالح') ||
        lower.contains('غير موجود') ||
        lower.contains('مستخدم بالفعل') ||
        lower.contains('مسجل دخول') ||
        lower.contains('انتهت صلاحية') ||
        lower.contains('انتهى رصيد') ||
        lower.contains('الرصيد منتهي') ||
        lower.contains('فشل تسجيل الدخول');
  }

  /// Checks if the current network captive portal requires signing in.
  Future<bool> checkPortalNeedsLogin(
    SettingsModel config, {
    Dio? customDio,
    bool? nativeCaptiveOverride,
  }) async {
    final isCaptive =
        nativeCaptiveOverride ?? await NativeBridge.checkIsCaptivePortal();
    if (isCaptive && customDio == null) {
      return true;
    }

    final baseUrl = config.url.replaceAll(RegExp(r'/+$'), '');
    final statusUrl = '$baseUrl/status';
    final loginUrl = '$baseUrl${config.loginPath}';
    final dio = customDio ?? _createDio(6000);

    try {
      final res = await dio.get(
        statusUrl,
        options: Options(followRedirects: false),
      );
      final code = res.statusCode ?? 0;
      final loc = (res.headers.value('location') ?? '').toLowerCase();
      final body = res.data.toString();

      if (code == 301 || code == 302 || code == 303) {
        if (loc.contains('login')) return true;
      }
      if (code == 200) {
        if (isSuccessBody(body)) {
          return false;
        }
        final lower = body.toLowerCase();
        if (lower.contains('name="${config.usernameField.toLowerCase()}"') ||
            lower.contains("name='${config.usernameField.toLowerCase()}'") ||
            lower.contains('login')) {
          return true;
        }
      }
    } catch (_) {
      try {
        final res = await dio.get(
          loginUrl,
          options: Options(followRedirects: false),
        );
        final code = res.statusCode ?? 0;
        final loc = (res.headers.value('location') ?? '').toLowerCase();
        final body = res.data.toString();
        if (code == 301 || code == 302 || code == 303) {
          if (loc.contains('status')) return false;
        }
        if (code == 200 && !isSuccessBody(body)) {
          return true;
        }
      } catch (_) {}
    }

    return isCaptive;
  }

  /// Sends portal logout requests and purges WebView & native cookies/cache.
  Future<void> logoutAndPurgeSession(
    SettingsModel config, {
    Dio? customDio,
  }) async {
    final baseUrl = config.url.replaceAll(RegExp(r'/+$'), '');
    final logoutUrl = '$baseUrl${config.logoutPath}';
    final eraseCookieUrl1 = logoutUrl.contains('?')
        ? '$logoutUrl&erase-cookie=1'
        : '$logoutUrl?erase-cookie=1';
    final eraseCookieUrlOn = logoutUrl.contains('?')
        ? '$logoutUrl&erase-cookie=on'
        : '$logoutUrl?erase-cookie=on';

    final dio = customDio ?? _createDio(8000);

    // 1. Send logout & cookie-erase requests to MikroTik portal
    for (final targetUrl in [logoutUrl, eraseCookieUrl1, eraseCookieUrlOn]) {
      try {
        await dio
            .get(targetUrl, options: Options(followRedirects: true))
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
    }

    // 2. Clear embedded WebView cookies, localStorage, and cache
    try {
      final browser = createPlatformBrowserController();
      if (browser != null) {
        await browser.clearCookies();
        await browser.clearLocalStorage();
        await browser.clearCache();
        browser.dispose();
      }
    } catch (_) {}

    // 3. Clear native Android WebStorage and cache
    await NativeBridge.clearWebStorageAndCache();
  }
}
