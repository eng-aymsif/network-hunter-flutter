import 'package:hive/hive.dart';

part 'settings_model.g.dart';

@HiveType(typeId: 1)
class SettingsModel {
  @HiveField(0)
  final String url;

  @HiveField(1)
  final String loginPath;

  @HiveField(2)
  final String logoutPath;

  @HiveField(3)
  final String startNumber;

  @HiveField(4)
  final int maxAttempts;

  @HiveField(5)
  final double delayBetween;

  @HiveField(6)
  final int navTimeout;

  @HiveField(7)
  final double postNavWait;

  @HiveField(8)
  final bool unbanOnError;

  @HiveField(9)
  final int unbanMaxRetries;

  @HiveField(10)
  final double unbanCooldown;

  @HiveField(11)
  final int maxConsecutiveErrors;

  @HiveField(12)
  final String usernameField;

  @HiveField(13)
  final String passwordField;

  @HiveField(14)
  final String customPassword;

  @HiveField(15)
  final bool useWebView;

  @HiveField(16)
  final bool injectSaleem;

  @HiveField(17)
  final bool injectSaveUsername;

  @HiveField(18)
  final bool usePopupSubmit;

  @HiveField(19)
  final bool resumeSaved;

  @HiveField(20)
  final bool skipAlreadyTested;

  @HiveField(21)
  final bool autoLoginWithHuntedCards;

  @HiveField(22)
  final int autoLoginCheckInterval;

  @HiveField(23)
  final String successSoundUri;

  @HiveField(24)
  final String successSoundName;

  @HiveField(25)
  final double successSoundVolume;

  @HiveField(26)
  final bool successSoundMuted;

  @HiveField(27)
  final bool successVibrationEnabled;

  @HiveField(28)
  final String errorSoundUri;

  @HiveField(29)
  final String errorSoundName;

  @HiveField(30)
  final double errorSoundVolume;

  @HiveField(31)
  final bool errorSoundMuted;

  @HiveField(32)
  final bool errorVibrationEnabled;

  @HiveField(33)
  final bool enableCardNotes;

  @HiveField(34)
  final bool enableExcelImportExport;

  static const String defaultSoundLabel = 'الصوت الافتراضي للتطبيق';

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
    );
  }
}
