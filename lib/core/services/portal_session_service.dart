import 'package:dio/dio.dart';
import 'package:networking/core/utils/native_bridge.dart';
import 'package:networking/data/models/settings_model.dart';
import 'package:networking/domain/engine/hunter_adapters.dart';
import 'package:networking/domain/engine/hunter_interfaces.dart';

/// Handles direct captive-portal HTTP session operations:
/// card login (with optional speed profile), captive-portal detection,
/// and full logout + browser/cache/cookie purge.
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

  /// Checks whether an HTML response body indicates an active logged-in session.
  bool isSuccessBody(String body) {
    final lower = body.toLowerCase();
    const successKeywords = [
      'logged in',
      'welcome',
      'you are logged in',
      'log off',
      'logout',
      'bytes up',
      'bytes down',
      'uptime',
      'session time',
      'connected',
      'مرحباً',
      'تم تسجيل الدخول',
      'تسجيل الخروج',
      'الوقت المتبقي',
      'الرصيد المتبقي',
    ];
    return successKeywords.any(lower.contains);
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
      // في بوابات المايكروتك، دالة copyTextValue(this.value) تنسخ قيمة السرعة إلى حقل domain
      if (speedFieldName.toLowerCase() != 'domain') {
        data['domain'] = effectiveSpeed;
      }
    }
    return data;
  }

  /// Submits a card login request and returns `true` on confirmed session success.
  /// When `config.useWebView` is enabled (and no `customDio` is injected), uses
  /// the embedded WebView so portal JS (`copyTextValue`, `saleem`, `saveUsername`,
  /// speed radio inputs, and popup submit) executes identically to the browser.
  Future<bool> loginWithCard({
    required String cardNumber,
    required SettingsModel config,
    Dio? customDio,
  }) async {
    final baseUrl = config.url.replaceAll(RegExp(r'/+$'), '');
    final loginUrl = '$baseUrl${config.loginPath}';

    if (config.useWebView && customDio == null) {
      final webViewResult = await _loginWithWebView(
        cardNumber: cardNumber,
        config: config,
        loginUrl: loginUrl,
      );
      if (webViewResult != null) {
        return webViewResult;
      }
    }

    final dio = customDio ?? _createDio(config.navTimeout);
    final data = buildLoginPayload(cardNumber: cardNumber, config: config);

    try {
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
        return location.toLowerCase().contains('status') ||
            !location.toLowerCase().contains('login');
      }
      if (statusCode == 200) {
        return isSuccessBody(body);
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Performs interactive WebView login (keeping the session active) so speed
  /// radio buttons + `copyTextValue(value)` + portal JS run natively.
  /// Returns `true` on success, `false` on definitive rejection, or `null` if
  /// WebView is unavailable on this platform so HTTP fallback can run.
  Future<bool?> _loginWithWebView({
    required String cardNumber,
    required SettingsModel config,
    required String loginUrl,
  }) async {
    final browser = createPlatformBrowserController();
    if (browser == null) return null;

    try {
      await browser.init();
      await browser.loadUrl(loginUrl);

      DomInspectionResult dom = const DomInspectionResult(isReady: false);
      for (int i = 0; i < 12; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
        dom = await browser.inspectLoginPage(
          expectedField: config.usernameField,
        );
        if (dom.isStatusPage) {
          return true;
        }
        if (dom.isReady) break;
      }

      if (!dom.isReady) {
        return null; // Fallback to direct HTTP POST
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
      if (!submitted) return null;

      final waitMs =
          ((config.postNavWait > 0 ? config.postNavWait : 5.0) * 1000)
              .clamp(3000, 12000)
              .toInt();
      final deadline = DateTime.now().add(Duration(milliseconds: waitMs));

      await Future.delayed(const Duration(milliseconds: 700));
      while (DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(milliseconds: 350));
        final curUrl = (await browser.currentUrl()).toLowerCase();
        if (curUrl.contains('/status')) {
          return true;
        }
        final checkDom = await browser.inspectLoginPage(
          expectedField: config.usernameField,
        );
        if (checkDom.isStatusPage) {
          return true;
        }
        final bodyText = (await browser.runJavaScriptReturningResult(
          '(document.body ? document.body.innerText : "") + " " + (document.title || "")',
        )).toString();
        final combined = '$bodyText ${browser.lastAlertMessage ?? ''}';
        if (isSuccessBody(combined)) {
          return true;
        }
        if (_isRejectionText(combined)) {
          return false;
        }
      }

      return false;
    } catch (_) {
      return null;
    } finally {
      browser.dispose();
    }
  }

  bool _isRejectionText(String text) {
    final lower = text.toLowerCase();
    return lower.contains('invalid') ||
        lower.contains('wrong password') ||
        lower.contains('expired') ||
        lower.contains('غير صحيح') ||
        lower.contains('غير صالح') ||
        lower.contains('انتهت صلاحية') ||
        lower.contains('انتهى رصيد') ||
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
