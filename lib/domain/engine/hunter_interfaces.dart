import 'dart:async';
import 'package:networking/data/models/settings_model.dart';

/// Engine high-level execution status
enum EngineStatus { ready, running, paused, stopping, unbanning, error }

/// Strict sequential state machine execution steps
enum HunterStep {
  idle,
  checkingConnectivity,
  preparingLoginPage,
  submittingLogin,
  verifyingResult,
  handlingSuccess,
  loggingOutAndPurging,
  unbanning,
}

/// Abstract database contract for engine persistence
abstract class HunterDatabase {
  Future<String?> getState(String key);
  Future<void> setState(String key, String value);
  Future<bool> saveFoundCard(
    String cardNumber,
    String loginUrl, {
    String notes = '',
    String wifiName = '',
  });
  Future<void> recordTestedCard({
    required String cardNumber,
    required String status,
    required String portalMessage,
    bool isLast = true,
  });
  Future<bool> isCardAlreadyTested(String cardNumber);
}

/// Abstract contract for network & Wi-Fi connectivity verification
abstract class ConnectivityChecker {
  Future<bool> isConnected(String targetUrl);
}

/// Abstract contract for audio alerts
abstract class HunterSoundPlayer {
  Future<void> playAlert({bool isError = false, SettingsModel? settings});
}

/// Abstract contract for unban operations
abstract class HunterUnbanHandler {
  Future<Map<String, dynamic>> performUnban({void Function(String)? log});
}

/// Abstract contract for delayer (for fast unit testing without real delays)
abstract class HunterDelayer {
  Future<void> delay(Duration duration);
}

/// Abstract contract for HTTP client operations
abstract class HunterHttpClient {
  Future<HunterHttpResponse> get(String url, {Map<String, dynamic>? queryParameters});
  Future<HunterHttpResponse> post(String url, {Map<String, dynamic>? data});
}

/// HTTP response abstraction
class HunterHttpResponse {
  final int statusCode;
  final dynamic data;
  final Map<String, List<String>> headers;

  HunterHttpResponse({
    required this.statusCode,
    required this.data,
    this.headers = const {},
  });

  String? get headerLocation {
    final loc = headers['location'];
    if (loc != null && loc.isNotEmpty) return loc.first;
    return null;
  }
}

/// Result of live DOM inspection on captive portal page
class DomInspectionResult {
  final bool isReady;
  final String url;
  final bool isOfflinePage;
  final bool isStatusPage;
  final bool hasUsernameInput;
  final bool hasSubmitButton;
  final String? errorMessage;
  final String? reason;

  const DomInspectionResult({
    required this.isReady,
    this.url = '',
    this.isOfflinePage = false,
    this.isStatusPage = false,
    this.hasUsernameInput = false,
    this.hasSubmitButton = false,
    this.errorMessage,
    this.reason,
  });
}

/// Parsed remaining time & data quota extracted from captive portal /status or /logout page.
class CardPortalSnapshot {
  final String? remainingTime;
  final String? remainingData;

  const CardPortalSnapshot({
    this.remainingTime,
    this.remainingData,
  });

  bool get hasAny =>
      (remainingTime != null && remainingTime!.trim().isNotEmpty) ||
      (remainingData != null && remainingData!.trim().isNotEmpty);

  String formatSummary() {
    final parts = <String>[];
    if (remainingTime != null && remainingTime!.trim().isNotEmpty) {
      parts.add('الوقت المتبقي: ${remainingTime!.trim()}');
    }
    if (remainingData != null && remainingData!.trim().isNotEmpty) {
      parts.add('التحميل المتبقي: ${remainingData!.trim()}');
    }
    return parts.join(' • ');
  }

  /// Parses `var time2 = "..."` and `var by = "..."` (or rendered Arabic values) from portal HTML/text.
  static CardPortalSnapshot? tryParseFromText(String raw) {
    if (raw.trim().isEmpty) return null;

    String? time;
    final timeVarMatch = RegExp(
      r'''var\s+time2\s*=\s*["']([^"']+)["']''',
      caseSensitive: false,
    ).firstMatch(raw);
    if (timeVarMatch != null) {
      time = formatDurationToken(timeVarMatch.group(1)!.trim());
    } else {
      final arabicTimeMatch = RegExp(
        r'(\d+\s*(?:يوم|أيام|ساعة|ساعات|دقيقة|دقائق|ثانية|ثوانٍ)(?:\s*و\s*\d+\s*(?:يوم|أيام|ساعة|ساعات|دقيقة|دقائق|ثانية|ثوانٍ))*)',
      ).firstMatch(raw);
      if (arabicTimeMatch != null) {
        time = arabicTimeMatch.group(1)!.trim();
      }
    }

    String? data;
    final byVarMatch = RegExp(
      r'''var\s+by\s*=\s*["']([^"']+)["']''',
      caseSensitive: false,
    ).firstMatch(raw);
    if (byVarMatch != null) {
      final val = byVarMatch.group(1)!.trim();
      if (val.toLowerCase() == 'unlimited') {
        data = 'مفتوح';
      } else if (val.isNotEmpty) {
        data = val;
      }
    } else {
      final sizeMatch = RegExp(
        r'(\d+(?:\.\d+)?\s*(?:KiB|MiB|GiB|KB|MB|GB))',
        caseSensitive: false,
      ).firstMatch(raw);
      if (sizeMatch != null) {
        data = sizeMatch.group(1)!.trim();
      } else if (raw.contains('التحميل المتبقي') && raw.contains('مفتوح')) {
        data = 'مفتوح';
      }
    }

    final snapshot = CardPortalSnapshot(
      remainingTime: time,
      remainingData: data,
    );
    return snapshot.hasAny ? snapshot : null;
  }

  static String formatDurationToken(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (!RegExp(r'[dhms]', caseSensitive: false).hasMatch(trimmed)) {
      return trimmed;
    }
    return trimmed
        .replaceAll('d', ' يوم و ')
        .replaceAll('h', ' ساعات و ')
        .replaceAll('m', ' دقيقة و ')
        .replaceAll('s', ' ثانية')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'\s*و\s*$'), '')
        .trim();
  }
}

/// Abstract contract for browser/webview interactions
abstract class HunterBrowserController {
  String? get lastAlertMessage => null;
  void clearLastAlert() {}
  Future<void> init({void Function(String)? onJsAlert});
  Future<void> loadUrl(String url);
  Future<String> currentUrl();
  Future<dynamic> runJavaScript(String script);
  Future<dynamic> runJavaScriptReturningResult(String script);
  Future<DomInspectionResult> inspectLoginPage({required String expectedField});
  Future<bool> submitCredentials({
    required String username,
    required String password,
    required String usernameField,
    required String passwordField,
    String speedField = 'speed',
    String speedValue = '',
    bool injectSaleem = true,
    bool injectSaveUsername = true,
    bool usePopupSubmit = true,
  });
  Future<void> executeLogout();
  Future<CardPortalSnapshot?> extractPortalSnapshot() async => null;
  Future<bool> isLogoutConfirmedPage() async => false;
  Future<void> clearCache();
  Future<void> clearLocalStorage();
  Future<void> clearCookies();
  void dispose();
}

/// Result of login verification
class LoginVerificationResult {
  final bool isSuccess;
  final bool isDefinitiveFailure;
  final bool isInconclusive;
  final String finalUrl;
  final String? error;
  final CardPortalSnapshot? portalSnapshot;

  const LoginVerificationResult.success(
    this.finalUrl, {
    this.portalSnapshot,
  })  : isSuccess = true,
        isDefinitiveFailure = false,
        isInconclusive = false,
        error = null;

  const LoginVerificationResult.definitiveFailure([this.finalUrl = ''])
      : isSuccess = false,
        isDefinitiveFailure = true,
        isInconclusive = false,
        error = null,
        portalSnapshot = null;

  const LoginVerificationResult.inconclusive({this.error, this.finalUrl = ''})
      : isSuccess = false,
        isDefinitiveFailure = false,
        isInconclusive = true,
        portalSnapshot = null;
}

/// Result of login page ready verification
class PageVerificationResult {
  final bool isReady;
  final String url;
  final String? error;
  final bool isNetworkError;

  const PageVerificationResult({
    required this.isReady,
    this.url = '',
    this.error,
    this.isNetworkError = false,
  });
}
