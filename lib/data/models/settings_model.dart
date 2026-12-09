class SettingsModel {
  final String url;
  final String loginPath;
  final String logoutPath;
  final String startNumber;
  final int maxAttempts;
  final double delayBetween;
  final int navTimeout;
  final double postNavWait;
  final bool unbanOnError;
  final int unbanMaxRetries;
  final double unbanCooldown;
  final int maxConsecutiveErrors;
  final String usernameField;
  final String passwordField;
  final String customPassword;
  final bool useWebView;
  final bool injectSaleem;
  final bool injectSaveUsername;
  final bool usePopupSubmit;
  final bool resumeSaved;
  final bool skipAlreadyTested;
  final bool autoLoginWithHuntedCards;
  final int autoLoginCheckInterval;
  final String successSoundUri;
  final String successSoundName;
  final double successSoundVolume;
  final bool successSoundMuted;
  final bool successVibrationEnabled;
  final String errorSoundUri;
  final String errorSoundName;
  final double errorSoundVolume;
  final bool errorSoundMuted;
  final bool errorVibrationEnabled;
  final bool enableCardNotes;
  final bool enableExcelImportExport;
  final bool enableCardWifiName;
  final bool enableConnectionSpeed;
  final String connectionSpeedValue;
  final String speedField;
  final bool fastAvailabilityLogout;
  final bool skipDelayAfterSuccessInAvailability;
  final bool fastHuntingLogout;
  final bool skipDelayAfterSuccessInHunting;

  static const String defaultSoundLabel = 'الصوت الافتراضي للتطبيق';
  static const String defaultConnectionSpeed = '256k/768k';
  static const String defaultSpeedField = 'speed';

  SettingsModel({
    this.url = 'http://a.com',
    this.loginPath = '/login',
    this.logoutPath = '/logout',
    this.startNumber = '',
    this.maxAttempts = 0,
    this.delayBetween = 10.0,
    this.navTimeout = 30000,
    this.postNavWait = 7.0,
    this.unbanOnError = true,
    this.unbanMaxRetries = 3,
    this.unbanCooldown = 5.0,
    this.maxConsecutiveErrors = 10,
    this.resumeSaved = true,
    this.usernameField = 'username',
    this.passwordField = 'password',
    this.customPassword = '',
    this.useWebView = true,
    this.injectSaleem = true,
    this.injectSaveUsername = true,
    this.usePopupSubmit = true,
    this.skipAlreadyTested = false,
    this.autoLoginWithHuntedCards = false,
    this.autoLoginCheckInterval = 15,
    this.successSoundUri = '',
    this.successSoundName = defaultSoundLabel,
    this.successSoundVolume = 1.0,
    this.successSoundMuted = false,
    this.successVibrationEnabled = true,
    this.errorSoundUri = '',
    this.errorSoundName = defaultSoundLabel,
    this.errorSoundVolume = 1.0,
    this.errorSoundMuted = false,
    this.errorVibrationEnabled = true,
    this.enableCardNotes = false,
    this.enableExcelImportExport = false,
    this.enableCardWifiName = false,
    this.enableConnectionSpeed = false,
    this.connectionSpeedValue = defaultConnectionSpeed,
    this.speedField = defaultSpeedField,
    this.fastAvailabilityLogout = true,
    this.skipDelayAfterSuccessInAvailability = true,
    this.fastHuntingLogout = false,
    this.skipDelayAfterSuccessInHunting = false,
  });

  SettingsModel copyWith({
    String? url,
    String? loginPath,
    String? logoutPath,
    String? startNumber,
    int? maxAttempts,
    double? delayBetween,
    int? navTimeout,
    double? postNavWait,
    bool? unbanOnError,
    int? unbanMaxRetries,
    double? unbanCooldown,
    int? maxConsecutiveErrors,
    bool? resumeSaved,
    String? usernameField,
    String? passwordField,
    String? customPassword,
    bool? useWebView,
    bool? injectSaleem,
    bool? injectSaveUsername,
    bool? usePopupSubmit,
    bool? skipAlreadyTested,
    bool? autoLoginWithHuntedCards,
    int? autoLoginCheckInterval,
    String? successSoundUri,
    String? successSoundName,
    double? successSoundVolume,
    bool? successSoundMuted,
    bool? successVibrationEnabled,
    String? errorSoundUri,
    String? errorSoundName,
    double? errorSoundVolume,
    bool? errorSoundMuted,
    bool? errorVibrationEnabled,
    bool? enableCardNotes,
    bool? enableExcelImportExport,
    bool? enableCardWifiName,
    bool? enableConnectionSpeed,
    String? connectionSpeedValue,
    String? speedField,
    bool? fastAvailabilityLogout,
    bool? skipDelayAfterSuccessInAvailability,
    bool? fastHuntingLogout,
    bool? skipDelayAfterSuccessInHunting,
  }) {
    return SettingsModel(
      url: url ?? this.url,
      loginPath: loginPath ?? this.loginPath,
      logoutPath: logoutPath ?? this.logoutPath,
      startNumber: startNumber ?? this.startNumber,
      maxAttempts: maxAttempts ?? this.maxAttempts,
      delayBetween: delayBetween ?? this.delayBetween,
      navTimeout: navTimeout ?? this.navTimeout,
      postNavWait: postNavWait ?? this.postNavWait,
      unbanOnError: unbanOnError ?? this.unbanOnError,
      unbanMaxRetries: unbanMaxRetries ?? this.unbanMaxRetries,
      unbanCooldown: unbanCooldown ?? this.unbanCooldown,
      maxConsecutiveErrors: maxConsecutiveErrors ?? this.maxConsecutiveErrors,
      resumeSaved: resumeSaved ?? this.resumeSaved,
      usernameField: usernameField ?? this.usernameField,
      passwordField: passwordField ?? this.passwordField,
      customPassword: customPassword ?? this.customPassword,
      useWebView: useWebView ?? this.useWebView,
      injectSaleem: injectSaleem ?? this.injectSaleem,
      injectSaveUsername: injectSaveUsername ?? this.injectSaveUsername,
      usePopupSubmit: usePopupSubmit ?? this.usePopupSubmit,
      skipAlreadyTested: skipAlreadyTested ?? this.skipAlreadyTested,
      autoLoginWithHuntedCards:
          autoLoginWithHuntedCards ?? this.autoLoginWithHuntedCards,
      autoLoginCheckInterval:
          autoLoginCheckInterval ?? this.autoLoginCheckInterval,
      successSoundUri: successSoundUri ?? this.successSoundUri,
      successSoundName: successSoundName ?? this.successSoundName,
      successSoundVolume: (successSoundVolume ?? this.successSoundVolume)
          .clamp(0.0, 1.0)
          .toDouble(),
      successSoundMuted: successSoundMuted ?? this.successSoundMuted,
      successVibrationEnabled:
          successVibrationEnabled ?? this.successVibrationEnabled,
      errorSoundUri: errorSoundUri ?? this.errorSoundUri,
      errorSoundName: errorSoundName ?? this.errorSoundName,
      errorSoundVolume: (errorSoundVolume ?? this.errorSoundVolume)
          .clamp(0.0, 1.0)
          .toDouble(),
      errorSoundMuted: errorSoundMuted ?? this.errorSoundMuted,
      errorVibrationEnabled:
          errorVibrationEnabled ?? this.errorVibrationEnabled,
      enableCardNotes: enableCardNotes ?? this.enableCardNotes,
      enableExcelImportExport:
          enableExcelImportExport ?? this.enableExcelImportExport,
      enableCardWifiName: enableCardWifiName ?? this.enableCardWifiName,
      enableConnectionSpeed:
          enableConnectionSpeed ?? this.enableConnectionSpeed,
      connectionSpeedValue: connectionSpeedValue ?? this.connectionSpeedValue,
      speedField: speedField ?? this.speedField,
      fastAvailabilityLogout:
          fastAvailabilityLogout ?? this.fastAvailabilityLogout,
      skipDelayAfterSuccessInAvailability:
          skipDelayAfterSuccessInAvailability ??
              this.skipDelayAfterSuccessInAvailability,
      fastHuntingLogout: fastHuntingLogout ?? this.fastHuntingLogout,
      skipDelayAfterSuccessInHunting:
          skipDelayAfterSuccessInHunting ?? this.skipDelayAfterSuccessInHunting,
    );
  }

  Map<String, String> toMap() {
    return {
      'URL': url,
      'LOGIN_PATH': loginPath,
      'LOGOUT_PATH': logoutPath,
      'START_NUMBER': startNumber,
      'MAX_ATTEMPTS': maxAttempts.toString(),
      'DELAY_BETWEEN': delayBetween.toString(),
      'NAV_TIMEOUT': navTimeout.toString(),
      'POST_NAV_WAIT': postNavWait.toString(),
      'UNBAN_ON_ERROR': unbanOnError ? '1' : '0',
      'UNBAN_MAX_RETRIES': unbanMaxRetries.toString(),
      'UNBAN_COOLDOWN': unbanCooldown.toString(),
      'MAX_CONSECUTIVE_ERRORS': maxConsecutiveErrors.toString(),
      'RESUME_SAVED': resumeSaved ? '1' : '0',
      'USERNAME_FIELD': usernameField,
      'PASSWORD_FIELD': passwordField,
      'CUSTOM_PASSWORD': customPassword,
      'USE_WEBVIEW': useWebView ? '1' : '0',
      'INJECT_SALEEM': injectSaleem ? '1' : '0',
      'INJECT_SAVE_USERNAME': injectSaveUsername ? '1' : '0',
      'USE_POPUP_SUBMIT': usePopupSubmit ? '1' : '0',
      'SKIP_ALREADY_TESTED': skipAlreadyTested ? '1' : '0',
      'AUTO_LOGIN_WITH_HUNTED_CARDS': autoLoginWithHuntedCards ? '1' : '0',
      'AUTO_LOGIN_CHECK_INTERVAL': autoLoginCheckInterval.toString(),
      'SUCCESS_SOUND_URI': successSoundUri,
      'SUCCESS_SOUND_NAME': successSoundName,
      'SUCCESS_SOUND_VOLUME': successSoundVolume.toString(),
      'SUCCESS_SOUND_MUTED': successSoundMuted ? '1' : '0',
      'SUCCESS_VIBRATION_ENABLED': successVibrationEnabled ? '1' : '0',
      'ERROR_SOUND_URI': errorSoundUri,
      'ERROR_SOUND_NAME': errorSoundName,
      'ERROR_SOUND_VOLUME': errorSoundVolume.toString(),
      'ERROR_SOUND_MUTED': errorSoundMuted ? '1' : '0',
      'ERROR_VIBRATION_ENABLED': errorVibrationEnabled ? '1' : '0',
      'ENABLE_CARD_NOTES': enableCardNotes ? '1' : '0',
      'ENABLE_EXCEL_IMPORT_EXPORT': enableExcelImportExport ? '1' : '0',
      'ENABLE_CARD_WIFI_NAME': enableCardWifiName ? '1' : '0',
      'ENABLE_CONNECTION_SPEED': enableConnectionSpeed ? '1' : '0',
      'CONNECTION_SPEED_VALUE': connectionSpeedValue,
      'SPEED_FIELD': speedField,
      'FAST_AVAILABILITY_LOGOUT': fastAvailabilityLogout ? '1' : '0',
      'SKIP_DELAY_AFTER_SUCCESS_AVAILABILITY':
          skipDelayAfterSuccessInAvailability ? '1' : '0',
      'FAST_HUNTING_LOGOUT': fastHuntingLogout ? '1' : '0',
      'SKIP_DELAY_AFTER_SUCCESS_HUNTING':
          skipDelayAfterSuccessInHunting ? '1' : '0',
    };
  }

  factory SettingsModel.fromMap(Map<String, dynamic> map) {
    bool parseBool(dynamic val, bool def) {
      if (val == null) return def;
      if (val is bool) return val;
      final s = val.toString().trim();
      return s == '1' || s.toLowerCase() == 'true';
    }

    int parseInt(dynamic val, int def) {
      if (val == null) return def;
      if (val is int) return val;
      return int.tryParse(val.toString()) ?? def;
    }

    double parseDouble(dynamic val, double def) {
      if (val == null) return def;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? def;
    }

    return SettingsModel(
      url: map['URL']?.toString() ?? 'http://a.com',
      loginPath: map['LOGIN_PATH']?.toString() ?? '/login',
      logoutPath: map['LOGOUT_PATH']?.toString() ?? '/logout',
      startNumber: map['START_NUMBER']?.toString() ?? '',
      maxAttempts: parseInt(map['MAX_ATTEMPTS'], 0),
      delayBetween: parseDouble(map['DELAY_BETWEEN'], 10.0),
      navTimeout: parseInt(map['NAV_TIMEOUT'], 30000),
      postNavWait: parseDouble(map['POST_NAV_WAIT'], 7.0),
      unbanOnError: parseBool(map['UNBAN_ON_ERROR'], true),
      unbanMaxRetries: parseInt(map['UNBAN_MAX_RETRIES'], 3),
      unbanCooldown: parseDouble(map['UNBAN_COOLDOWN'], 5.0),
      maxConsecutiveErrors: parseInt(map['MAX_CONSECUTIVE_ERRORS'], 10),
      resumeSaved: parseBool(map['RESUME_SAVED'], true),
      usernameField: map['USERNAME_FIELD']?.toString() ?? 'username',
      passwordField: map['PASSWORD_FIELD']?.toString() ?? 'password',
      customPassword: map['CUSTOM_PASSWORD']?.toString() ?? '',
      useWebView: parseBool(map['USE_WEBVIEW'], true),
      injectSaleem: parseBool(map['INJECT_SALEEM'], true),
      injectSaveUsername: parseBool(map['INJECT_SAVE_USERNAME'], true),
      usePopupSubmit: parseBool(map['USE_POPUP_SUBMIT'], true),
      skipAlreadyTested: parseBool(map['SKIP_ALREADY_TESTED'], false),
      autoLoginWithHuntedCards:
          parseBool(map['AUTO_LOGIN_WITH_HUNTED_CARDS'], false),
      autoLoginCheckInterval:
          parseInt(map['AUTO_LOGIN_CHECK_INTERVAL'], 15),
      successSoundUri: map['SUCCESS_SOUND_URI']?.toString() ?? '',
      successSoundName:
          map['SUCCESS_SOUND_NAME']?.toString() ?? defaultSoundLabel,
      successSoundVolume:
          parseDouble(map['SUCCESS_SOUND_VOLUME'], 1.0).clamp(0.0, 1.0).toDouble(),
      successSoundMuted: parseBool(map['SUCCESS_SOUND_MUTED'], false),
      successVibrationEnabled:
          parseBool(map['SUCCESS_VIBRATION_ENABLED'], true),
      errorSoundUri: map['ERROR_SOUND_URI']?.toString() ?? '',
      errorSoundName: map['ERROR_SOUND_NAME']?.toString() ?? defaultSoundLabel,
      errorSoundVolume:
          parseDouble(map['ERROR_SOUND_VOLUME'], 1.0).clamp(0.0, 1.0).toDouble(),
      errorSoundMuted: parseBool(map['ERROR_SOUND_MUTED'], false),
      errorVibrationEnabled: parseBool(map['ERROR_VIBRATION_ENABLED'], true),
      enableCardNotes: parseBool(map['ENABLE_CARD_NOTES'], false),
      enableExcelImportExport:
          parseBool(map['ENABLE_EXCEL_IMPORT_EXPORT'], false),
      enableCardWifiName: parseBool(map['ENABLE_CARD_WIFI_NAME'], false),
      enableConnectionSpeed: parseBool(map['ENABLE_CONNECTION_SPEED'], false),
      connectionSpeedValue:
          map['CONNECTION_SPEED_VALUE']?.toString() ?? defaultConnectionSpeed,
      speedField: map['SPEED_FIELD']?.toString() ?? defaultSpeedField,
      fastAvailabilityLogout:
          parseBool(map['FAST_AVAILABILITY_LOGOUT'], true),
      skipDelayAfterSuccessInAvailability:
          parseBool(map['SKIP_DELAY_AFTER_SUCCESS_AVAILABILITY'], true),
      fastHuntingLogout: parseBool(map['FAST_HUNTING_LOGOUT'], false),
      skipDelayAfterSuccessInHunting:
          parseBool(map['SKIP_DELAY_AFTER_SUCCESS_HUNTING'], false),
    );
  }
}
