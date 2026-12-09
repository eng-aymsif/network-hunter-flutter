import 'dart:async';
import 'dart:convert';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:networking/core/utils/platform_env.dart';
import 'package:networking/core/utils/sound_helper.dart';
import 'package:networking/data/datasources/unban_service.dart';
import 'package:networking/data/models/settings_model.dart';
import 'package:networking/domain/engine/hunter_interfaces.dart';

HunterBrowserController? createPlatformBrowserController() =>
    PlatformEnv.isAndroid ? FlutterHunterBrowserController() : null;
HunterSoundPlayer createPlatformSoundPlayer() => FlutterHunterSoundPlayer();
HunterUnbanHandler createPlatformUnbanHandler() => FlutterHunterUnbanHandler();

class FlutterHunterSoundPlayer implements HunterSoundPlayer {
  @override
  Future<void> playAlert({bool isError = false, SettingsModel? settings}) async {
    try {
      await SoundHelper.playAlert(isError: isError, settings: settings);
    } catch (_) {}
  }
}

class FlutterHunterUnbanHandler implements HunterUnbanHandler {
  @override
  Future<Map<String, dynamic>> performUnban({void Function(String)? log}) =>
      UnbanService.performUnban(log: log);
}

class FlutterHunterBrowserController implements HunterBrowserController {
  WebViewController? _controller;
  void Function(String)? _onJsAlert;
  int _consecutiveJsTimeouts = 0;

  String? _lastAlertMessage;

  @override
  String? get lastAlertMessage => _lastAlertMessage;

  @override
  void clearLastAlert() {
    _lastAlertMessage = null;
  }

  Future<void> _recoverControllerIfHung() async {
    _consecutiveJsTimeouts++;
    if (_consecutiveJsTimeouts >= 2) {
      _consecutiveJsTimeouts = 0;
      _controller = null;
      await init(onJsAlert: _onJsAlert);
    }
  }

  @override
  Future<void> init({void Function(String)? onJsAlert}) async {
    _onJsAlert = onJsAlert ?? _onJsAlert;
    _consecutiveJsTimeouts = 0;
    const alertSuppressorScript = '''
      (function() {
        if (window.__alertInterceptionActive) return;
        window.__alertInterceptionActive = true;

        var originalAlert = window.alert;
        window.alert = function(msg) {
          try {
            if (window.BrowserAlertBridge) {
              window.BrowserAlertBridge.postMessage(String(msg || ''));
            }
          } catch(e) {}
          return true;
        };

        window.confirm = function(msg) {
          try {
            if (window.BrowserAlertBridge) {
              window.BrowserAlertBridge.postMessage(String(msg || ''));
            }
          } catch(e) {}
          return true;
        };

        window.prompt = function(msg, defaultText) {
          try {
            if (window.BrowserAlertBridge) {
              window.BrowserAlertBridge.postMessage(String(msg || ''));
            }
          } catch(e) {}
          return defaultText || '';
        };
      })();
    ''';

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'BrowserAlertBridge',
        onMessageReceived: (JavaScriptMessage msg) {
          _lastAlertMessage = msg.message;
          onJsAlert?.call(msg.message);
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) async {
            try {
              await _controller?.runJavaScript(alertSuppressorScript);
            } catch (_) {}
          },
          onPageFinished: (url) async {
            try {
              await _controller?.runJavaScript(alertSuppressorScript);
            } catch (_) {}
          },
        ),
      );
  }

  @override
  Future<void> loadUrl(String url) async {
    if (_controller == null) await init();
    try {
      await _controller!.loadRequest(Uri.parse(url)).timeout(
        const Duration(seconds: 8),
        onTimeout: () {},
      );
    } catch (_) {}
  }

  @override
  Future<String> currentUrl() async {
    if (_controller == null) return '';
    try {
      return (await _controller!.currentUrl().timeout(
            const Duration(seconds: 4),
            onTimeout: () => '',
          )) ??
          '';
    } catch (_) {
      return '';
    }
  }

  @override
  Future<dynamic> runJavaScript(String script) async {
    if (_controller == null) return null;
    try {
      return await _controller!.runJavaScript(script).timeout(
            const Duration(seconds: 5),
            onTimeout: () {},
          );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<dynamic> runJavaScriptReturningResult(String script) async {
    if (_controller == null) return '';
    try {
      return await _controller!.runJavaScriptReturningResult(script).timeout(
            const Duration(seconds: 5),
            onTimeout: () => '',
          );
    } catch (_) {
      return '';
    }
  }

  @override
  Future<DomInspectionResult> inspectLoginPage({required String expectedField}) async {
    if (_controller == null) {
      return const DomInspectionResult(isReady: false, reason: 'controller_null');
    }

    try {
      final jsInspect = '''
        (function() {
          try {
            if (!document || !document.body) {
              return JSON.stringify({ ready: false, reason: "document_not_ready" });
            }
            var text = (document.body.innerText || "") + " " + (document.title || "");
            
            // Check for browser network / offline error pages
            if (text.indexOf("ERR_INTERNET_DISCONNECTED") !== -1 ||
                text.indexOf("ERR_NAME_NOT_RESOLVED") !== -1 ||
                text.indexOf("ERR_CONNECTION_REFUSED") !== -1 ||
                text.indexOf("ERR_ADDRESS_UNREACHABLE") !== -1 ||
                text.indexOf("Webpage not available") !== -1 ||
                text.indexOf("الصفحة غير متاحة") !== -1 ||
                text.indexOf("تعذر الاتصال") !== -1) {
              return JSON.stringify({ ready: false, isOfflinePage: true, reason: "browser_offline_error" });
            }

            var href = window.location.href || "";
            var isStatus = window.location.pathname.split('/').some(function(part) {
                             return part.toLowerCase() === "status";
                           }) ||
                           text.indexOf("الوقت المتبقي") !== -1 ||
                           text.indexOf("اضغط هنا لتسجيل الخروج") !== -1;
            if (isStatus) {
              return JSON.stringify({ ready: false, isStatusPage: true, reason: "router_session_active", url: href });
            }

            var u = document.querySelector('#username') ||
                    document.querySelector('input[name="username"]') ||
                    document.querySelector('input[name="$expectedField"]') ||
                    document.querySelector('input[type="text"]');
            var p = document.querySelector('#password') ||
                    document.querySelector('input[name="password"]') ||
                    document.querySelector('input[type="password"]');
            var btn = document.querySelector('input[type="submit"]') ||
                      document.querySelector('button[type="submit"]') ||
                      document.querySelector('input[type="button"]') ||
                      document.querySelector('button');

            if (!u) {
              return JSON.stringify({ ready: false, reason: "username_input_missing", url: href });
            }
            if (!btn) {
              return JSON.stringify({ ready: false, reason: "submit_button_missing", url: href });
            }

            // Clear any residual input values to ensure clean state
            u.value = '';
            if (p) p.value = '';

            return JSON.stringify({
              ready: true,
              url: href,
              hasUsernameInput: true,
              hasSubmitButton: true
            });
          } catch(e) {
            return JSON.stringify({ ready: false, reason: "js_exception: " + e.toString() });
          }
        })();
      ''';

      final rawResult = await _controller!
          .runJavaScriptReturningResult(jsInspect)
          .timeout(
            const Duration(seconds: 5),
            onTimeout: () => '__JS_TIMEOUT__',
          );
      final raw = rawResult.toString();
      if (raw == '__JS_TIMEOUT__') {
        await _recoverControllerIfHung();
        return const DomInspectionResult(
          isReady: false,
          reason: 'inspect_js_timeout',
        );
      }
      _consecutiveJsTimeouts = 0;
      // On some platforms, result might be surrounded by quotes or escaped JSON
      String cleanJson = raw;
      if (cleanJson.startsWith('"') && cleanJson.endsWith('"')) {
        cleanJson = jsonDecode(cleanJson) as String;
      }
      final parsed = jsonDecode(cleanJson) as Map<String, dynamic>;

      return DomInspectionResult(
        isReady: parsed['ready'] == true,
        url: parsed['url']?.toString() ?? '',
        isOfflinePage: parsed['isOfflinePage'] == true,
        isStatusPage: parsed['isStatusPage'] == true,
        hasUsernameInput: parsed['hasUsernameInput'] == true,
        hasSubmitButton: parsed['hasSubmitButton'] == true,
        reason: parsed['reason']?.toString(),
      );
    } catch (e) {
      return DomInspectionResult(isReady: false, reason: 'inspect_failed: $e');
    }
  }

  @override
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
  }) async {
    if (_controller == null) return false;

    final encodedSpeedField = jsonEncode(
      speedField.trim().isNotEmpty ? speedField.trim() : 'speed',
    );
    final encodedSpeedValue = jsonEncode(speedValue.trim());

    final jsSubmit = '''
      (function() {
        var u = document.querySelector('#username') ||
                document.querySelector('input[name="username"]') ||
                document.querySelector('input[name="$usernameField"]') ||
                document.querySelector('input[type="text"]');
        if (!u) return false;

        u.value = '$username';
        u.dispatchEvent(new Event('input', { bubbles: true }));
        u.dispatchEvent(new Event('change', { bubbles: true }));

        if ('$password'.length > 0) {
          var p = document.querySelector('#password') ||
                  document.querySelector('input[name="password"]') ||
                  document.querySelector('input[name="$passwordField"]') ||
                  document.querySelector('input[type="password"]');
          if (p) {
            p.value = '$password';
            p.dispatchEvent(new Event('input', { bubbles: true }));
            p.dispatchEvent(new Event('change', { bubbles: true }));
          }
        }

        // دالة مساعدة لتطبيق سرعة الاستخدام (راديو أو حقل + copyTextValue + domain)
        function applyConfiguredSpeed() {
          var sField = $encodedSpeedField;
          var sVal = $encodedSpeedValue;
          if (!sVal || sVal.length === 0) return;
          try {
            var radios = document.querySelectorAll('input[type="radio"][name="' + sField + '"], input[type="radio"]#' + sField);
            var matchedRadio = null;
            for (var i = 0; i < radios.length; i++) {
              if (radios[i].value === sVal) {
                matchedRadio = radios[i];
                break;
              }
            }
            if (matchedRadio) {
              matchedRadio.checked = true;
              matchedRadio.click();
              matchedRadio.dispatchEvent(new Event('change', { bubbles: true }));
            } else {
              var speedEl = document.querySelector('select[name="' + sField + '"]') ||
                            document.querySelector('input[name="' + sField + '"]');
              if (speedEl) {
                speedEl.value = sVal;
                speedEl.dispatchEvent(new Event('input', { bubbles: true }));
                speedEl.dispatchEvent(new Event('change', { bubbles: true }));
              }
            }
            if (typeof copyTextValue === 'function') {
              copyTextValue(sVal);
            }
            var domainEl = document.querySelector('input[name="domain"]') ||
                           document.getElementById('domain');
            if (domainEl && (!domainEl.value || domainEl.value !== sVal)) {
              domainEl.value = sVal;
              domainEl.dispatchEvent(new Event('change', { bubbles: true }));
            }
          } catch(e) {}
        }

        applyConfiguredSpeed();

        // 1. استدعاء دالة saveUsername() إن كان الخيار مفعلاً
        if ($injectSaveUsername) {
          try {
            if (typeof saveUsername === 'function') {
              saveUsername();
            }
          } catch(e) {}
        }

        // 2. استدعاء دالة saleem() إن كان الخيار مفعلاً
        if ($injectSaleem) {
          try {
            if (typeof saleem === 'function') {
              saleem();
            }
          } catch(e) {}
        }

        // 3. تحديد آلية التخطي والإرسال (عبر Popup أو زر Submit مباشر)
        if ($usePopupSubmit) {
          var btn = document.querySelector('input[type="button"]');
          if (btn) btn.click();

          var popup = document.getElementById('popup');
          if (popup) popup.style.display = 'block';

          setTimeout(function() {
            applyConfiguredSpeed();
            var sub = document.querySelector('#popup input[type="submit"]') ||
                      document.querySelector('input[type="submit"]') ||
                      document.querySelector('button[type="submit"]');
            if (sub) {
              sub.click();
            } else if (document.forms.length > 0) {
              document.forms[0].submit();
            }
          }, 300);
        } else {
          // إرسال مباشر عبر زر Submit أسفل حقل الـ Username
          var directSub = document.querySelector('form input[type="submit"]:not(#popup input)') ||
                          document.querySelector('input[type="submit"]') ||
                          document.querySelector('button[type="submit"]');
          if (directSub) {
            directSub.click();
          } else if (document.forms.length > 0) {
            document.forms[0].submit();
          }
        }

        return true;
      })();
    ''';

    try {
      await _controller!.runJavaScript(jsSubmit).timeout(
            const Duration(seconds: 5),
          );
      _consecutiveJsTimeouts = 0;
      return true;
    } on TimeoutException {
      await _recoverControllerIfHung();
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> executeLogout() async {
    if (_controller == null) {
      throw StateError('Cannot execute logout before initializing the browser.');
    }

    final jsLogout = '''
      (function() {
        try {
          if (typeof deleteAllCookies === 'function') {
            deleteAllCookies();
          }
        } catch(e) {}

        try {
          if (window.sessionStorage) window.sessionStorage.clear();
        } catch(e) {}
        try {
          if (window.localStorage) window.localStorage.clear();
        } catch(e) {}

        try {
          var form = document.forms['logout'] || document.querySelector('form[name="logout"]') || document.querySelector('form[action*="logout"]');
          if (form) {
            var btn = form.querySelector('input[type="submit"].logoff') || form.querySelector('input.logoff') || form.querySelector('input[type="submit"]');
            if (btn) {
              btn.click();
              return "clicked_btn";
            } else {
              form.submit();
              return "submitted_form";
            }
          }
        } catch(e) {}

        try {
          var allInputs = document.querySelectorAll('input[type="submit"], input[type="button"], a');
          for (var i = 0; i < allInputs.length; i++) {
            var el = allInputs[i];
            var val = (el.value || el.innerText || el.textContent || '').trim();
            if (val.indexOf('تسجيل الدخول بكرت جديد') !== -1 || (el.getAttribute('onclick') && el.getAttribute('onclick').indexOf('deleteAllCookies') !== -1)) {
              el.click();
              return "clicked_new_card";
            }
          }
        } catch(e) {}
        return "fallback";
      })();
    ''';

    try {
      await _controller!.runJavaScript(jsLogout).timeout(
            const Duration(seconds: 5),
          );
      _consecutiveJsTimeouts = 0;
    } on TimeoutException {
      await _recoverControllerIfHung();
    }
  }

  @override
  Future<CardPortalSnapshot?> extractPortalSnapshot() async {
    if (_controller == null) return null;
    try {
      const jsExtract = '''
        (function() {
          try {
            var html = document.documentElement ? document.documentElement.innerHTML : "";
            var text = document.body ? (document.body.innerText || "") : "";
            var t = (typeof time2 !== "undefined" && time2) ? String(time2) : "";
            var b = (typeof by !== "undefined" && by) ? String(by) : "";
            return JSON.stringify({ time2: t, by: b, text: text, html: html.slice(0, 6000) });
          } catch(e) {
            return "";
          }
        })();
      ''';
      final raw = (await _controller!
              .runJavaScriptReturningResult(jsExtract)
              .timeout(const Duration(seconds: 4), onTimeout: () => ''))
          .toString();
      if (raw.isEmpty || raw == 'null') return null;

      String cleanJson = raw;
      if (cleanJson.startsWith('"') && cleanJson.endsWith('"')) {
        cleanJson = jsonDecode(cleanJson) as String;
      }
      final parsed = jsonDecode(cleanJson) as Map<String, dynamic>;
      final jsTime = (parsed['time2'] ?? '').toString().trim();
      final jsBy = (parsed['by'] ?? '').toString().trim();
      if (jsTime.isNotEmpty || jsBy.isNotEmpty) {
        final formattedTime =
            jsTime.isNotEmpty ? CardPortalSnapshot.formatDurationToken(jsTime) : null;
        final formattedData = jsBy.isEmpty
            ? null
            : (jsBy.toLowerCase() == 'unlimited' ? 'مفتوح' : jsBy);
        final snap = CardPortalSnapshot(
          remainingTime: formattedTime,
          remainingData: formattedData,
        );
        if (snap.hasAny) return snap;
      }
      final combined = '${parsed['text'] ?? ''}\n${parsed['html'] ?? ''}';
      return CardPortalSnapshot.tryParseFromText(combined);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> isLogoutConfirmedPage() async {
    if (_controller == null) return false;
    try {
      const jsCheck = '''
        (function() {
          try {
            var href = (window.location.href || "").toLowerCase();
            var text = (document.body ? (document.body.innerText || "") : "") + " " + (document.title || "");
            var confirmed = href.indexOf("/logout") !== -1 ||
                            text.indexOf("تم تسجيل الخروج بنجاح") !== -1 ||
                            text.indexOf("تسجيل الدخول بكرت جديد") !== -1 ||
                            text.toLowerCase().indexOf("you have just logged out") !== -1;
            if (confirmed) {
              try {
                if (typeof deleteAllCookies === "function") {
                  deleteAllCookies();
                }
              } catch(e) {}
            }
            return confirmed ? "1" : "0";
          } catch(e) {
            return "0";
          }
        })();
      ''';
      final raw = (await _controller!
              .runJavaScriptReturningResult(jsCheck)
              .timeout(const Duration(seconds: 4), onTimeout: () => '0'))
          .toString()
          .replaceAll('"', '')
          .trim();
      return raw == '1' || raw == 'true';
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> clearCache() async {
    try {
      await _controller?.clearCache().timeout(
            const Duration(seconds: 4),
            onTimeout: () {},
          );
    } catch (_) {}
  }

  @override
  Future<void> clearLocalStorage() async {
    try {
      await _controller?.clearLocalStorage().timeout(
            const Duration(seconds: 4),
            onTimeout: () {},
          );
    } catch (_) {}
  }

  @override
  Future<void> clearCookies() async {
    try {
      await WebViewCookieManager().clearCookies().timeout(
            const Duration(seconds: 4),
            onTimeout: () => false,
          );
    } catch (_) {}
  }

  @override
  void dispose() {
    _controller = null;
  }
}
