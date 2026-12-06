import 'package:audioplayers/audioplayers.dart';
import 'package:networking/core/utils/native_bridge.dart';
import 'package:networking/core/utils/platform_env.dart';
import 'package:networking/data/models/settings_model.dart';

class SoundHelper {
  static final AudioPlayer _player = AudioPlayer();

  /// تشغيل تنبيه الصوت والاهتزاز حسب إعدادات المستخدم (نجاح الاصطياد أو الفشل/الحظر)
  static Future<void> playAlert({
    bool isError = false,
    SettingsModel? settings,
  }) async {
    final s = settings ?? SettingsModel();
    final soundUri = isError ? s.errorSoundUri : s.successSoundUri;
    final volume = isError ? s.errorSoundVolume : s.successSoundVolume;
    final muted = isError ? s.errorSoundMuted : s.successSoundMuted;
    final vibrate = isError
        ? s.errorVibrationEnabled
        : s.successVibrationEnabled;

    await playConfiguredAlert(
      isError: isError,
      soundUri: soundUri,
      volume: volume,
      muted: muted,
      vibrate: vibrate,
    );
  }

  /// معاينة فعلية لصوت التنبيه بمستوى الصوت المحدد
  static Future<void> previewAlert({
    required bool isError,
    required String soundUri,
    required double volume,
    bool muted = false,
    bool vibrate = false,
  }) async {
    await playConfiguredAlert(
      isError: isError,
      soundUri: soundUri,
      volume: volume,
      muted: muted,
      vibrate: vibrate,
    );
  }

  static Future<void> playConfiguredAlert({
    required bool isError,
    required String soundUri,
    required double volume,
    required bool muted,
    required bool vibrate,
  }) async {
    try {
      final clampedVol = volume.clamp(0.0, 1.0).toDouble();
      if (PlatformEnv.isAndroid) {
        // تشغيل الصوت والاهتزاز عبر خدمة أندرويد الأصلية فقط (مرة واحدة نظيفة بدون تداخل)
        await NativeBridge.playAlertSound(
          isError: isError,
          soundUri: soundUri,
          volume: clampedVol,
          muted: muted,
          vibrate: vibrate,
        );
        return;
      }

      // على ويندوز أو الويب: تشغيل ملف الصوت المدمج عبر audioplayers مع احترام الكتم ومستوى الصوت
      if (muted || clampedVol <= 0.0) {
        await _player.stop();
        return;
      }
      final fileName = isError ? 'sounds/alert_error.mp3' : 'sounds/alert.mp3';
      await _player.stop();
      await _player.setVolume(clampedVol);
      await _player.play(AssetSource(fileName));
    } catch (_) {
      // Ignore audio playback errors if sound device is not ready
    }
  }

  /// إيقاف أي صوت معاينة أو تنبيه جارٍ
  static Future<void> stop() async {
    try {
      if (PlatformEnv.isAndroid) {
        await NativeBridge.stopAlertSound();
      } else {
        await _player.stop();
      }
    } catch (_) {}
  }

  static void dispose() {
    _player.dispose();
  }
}
