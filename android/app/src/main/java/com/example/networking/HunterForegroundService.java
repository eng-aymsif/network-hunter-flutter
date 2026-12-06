package com.example.networking;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.content.res.AssetFileDescriptor;
import android.media.AudioAttributes;
import android.media.AudioManager;
import android.media.MediaPlayer;
import android.net.Uri;
import android.net.wifi.WifiManager;
import android.os.Build;
import android.os.IBinder;
import android.os.PowerManager;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.os.VibratorManager;
import androidx.annotation.Nullable;
import androidx.core.app.NotificationCompat;
import io.flutter.FlutterInjector;

public class HunterForegroundService extends Service {
    public static final String CHANNEL_LIVE_ID = "hunter_live_status_channel";
    public static final String CHANNEL_ALERT_ID = "hunter_custom_sound_alerts_v4";
    public static final int LIVE_NOTIFICATION_ID = 1001;

    private static MediaPlayer activeMediaPlayer;

    public static final String ACTION_START = "ACTION_START";
    public static final String ACTION_UPDATE = "ACTION_UPDATE";
    public static final String ACTION_STOP = "ACTION_STOP";

    private PowerManager.WakeLock wakeLock;
    private WifiManager.WifiLock wifiLock;

    @Override
    public void onCreate() {
        super.onCreate();
        createNotificationChannels(this);
        acquireLocks();

        // Android 14: استدعاء startForeground فوراً في onCreate لمنع انتهاء مهلة الـ 5 ثوانٍ
        try {
            Notification initNotif = buildLiveNotification(
                this,
                "Network Hunter • قيد الفحص والاصطياد 🚀",
                "جاري فحص واصطياد كروت الشبكة...",
                null
            );
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    LIVE_NOTIFICATION_ID,
                    initNotif,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
                );
            } else {
                startForeground(LIVE_NOTIFICATION_ID, initNotif);
            }
        } catch (Exception e) {
            android.util.Log.e("HunterFGS", "Error calling startForeground in onCreate: " + e.getMessage());
        }
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent != null ? intent.getAction() : ACTION_START;
        if (ACTION_STOP.equals(action)) {
            releaseLocks();
            stopForeground(true);
            stopSelf();
            return START_NOT_STICKY;
        }

        String title = intent != null ? intent.getStringExtra("title") : null;
        String body = intent != null ? intent.getStringExtra("body") : null;
        String subText = intent != null ? intent.getStringExtra("subText") : null;

        if (title == null) title = "Network Hunter • قيد الفحص والاصطياد 🚀";
        if (body == null) body = "جاري فحص واصطياد كروت الشبكة...";

        Notification notification = buildLiveNotification(this, title, body, subText);

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    LIVE_NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
                );
            } else {
                startForeground(LIVE_NOTIFICATION_ID, notification);
            }
        } catch (Exception e) {
            android.util.Log.e("HunterFGS", "Error in startForeground: " + e.getMessage());
            NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm != null) {
                nm.notify(LIVE_NOTIFICATION_ID, notification);
            }
        }

        return START_NOT_STICKY;
    }

    @Override
    public void onTaskRemoved(Intent rootIntent) {
        // إيقاف الخدمة وإزالة إشعارها تلقائياً عند سحب التطبيق لإغلاقه من قائمة التطبيقات الأخيرة
        stopAlertSound();
        releaseLocks();
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE);
        } else {
            stopForeground(true);
        }
        stopSelf();
        super.onTaskRemoved(rootIntent);
    }

    private void acquireLocks() {
        try {
            PowerManager pm = (PowerManager) getSystemService(Context.POWER_SERVICE);
            if (pm != null && (wakeLock == null || !wakeLock.isHeld())) {
                wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "NetworkHunter::CpuWakeLock");
                wakeLock.setReferenceCounted(false);
                wakeLock.acquire();
            }
        } catch (Exception ignored) {}

        try {
            WifiManager wm = (WifiManager) getApplicationContext().getSystemService(Context.WIFI_SERVICE);
            if (wm != null && (wifiLock == null || !wifiLock.isHeld())) {
                int lockType = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
                        ? WifiManager.WIFI_MODE_FULL_LOW_LATENCY
                        : WifiManager.WIFI_MODE_FULL_HIGH_PERF;
                wifiLock = wm.createWifiLock(lockType, "NetworkHunter::WifiWakeLock");
                wifiLock.setReferenceCounted(false);
                wifiLock.acquire();
            }
        } catch (Exception ignored) {}
    }

    private void releaseLocks() {
        try {
            if (wakeLock != null && wakeLock.isHeld()) {
                wakeLock.release();
            }
        } catch (Exception ignored) {}

        try {
            if (wifiLock != null && wifiLock.isHeld()) {
                wifiLock.release();
            }
        } catch (Exception ignored) {}
    }

    @Override
    public void onDestroy() {
        releaseLocks();
        super.onDestroy();
    }

    @Nullable
    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    public static void createNotificationChannels(Context context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            NotificationManager nm = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm == null) return;

            // 1. قناة المعاينة الحية الدائمة (هادئة لعدم الإزعاج مع كل تحديث رقم)
            NotificationChannel liveChannel = new NotificationChannel(
                    CHANNEL_LIVE_ID,
                    "المعاينة الحية للفحص (Live Status)",
                    NotificationManager.IMPORTANCE_LOW
            );
            liveChannel.setDescription("يعرض حالة الفحص المباشرة ورقم الكرت الحالي وعدد المحاولات في الخلفية");
            liveChannel.setShowBadge(false);
            nm.createNotificationChannel(liveChannel);

            // 2. قناة التنبيهات الحرجة (نجاح اصطياد كرت أو حدوث خلل)
            // الصوت والاهتزاز يتم التحكم بهما برمجياً حسب إعدادات المستخدم في التطبيق
            NotificationChannel alertChannel = new NotificationChannel(
                    CHANNEL_ALERT_ID,
                    "تنبيهات اصطياد الكروت والأخطاء الحرجة",
                    NotificationManager.IMPORTANCE_HIGH
            );
            alertChannel.setDescription("إشعارات فورية بصوت واهتزاز قابلين للتخصيص من إعدادات التطبيق");
            alertChannel.enableVibration(false);
            alertChannel.setBypassDnd(true);
            alertChannel.setSound(null, null);

            nm.createNotificationChannel(alertChannel);
        }
    }

    /**
     * إيقاف أي صوت تنبيه أو معاينة جارية حالياً وتحرير الموارد بأمان.
     */
    public static synchronized void stopAlertSound() {
        if (activeMediaPlayer != null) {
            try {
                if (activeMediaPlayer.isPlaying()) {
                    activeMediaPlayer.stop();
                }
            } catch (Exception ignored) {}
            try {
                activeMediaPlayer.release();
            } catch (Exception ignored) {}
            activeMediaPlayer = null;
        }
    }

    /**
     * تشغيل الاهتزاز برمجياً بنمط مميز للنجاح مقابل الخطأ/الحظر.
     */
    public static void triggerVibration(Context context, boolean isError) {
        try {
            long[] pattern = isError
                    ? new long[]{0, 450, 150, 450}
                    : new long[]{0, 250, 120, 400};

            Vibrator vibrator = null;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                VibratorManager vm = (VibratorManager) context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE);
                if (vm != null) {
                    vibrator = vm.getDefaultVibrator();
                }
            } else {
                @SuppressWarnings("deprecation")
                Vibrator legacy = (Vibrator) context.getSystemService(Context.VIBRATOR_SERVICE);
                vibrator = legacy;
            }

            if (vibrator != null && vibrator.hasVibrator()) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(VibrationEffect.createWaveform(pattern, -1));
                } else {
                    @SuppressWarnings("deprecation")
                    long[] legacyPattern = pattern;
                    vibrator.vibrate(legacyPattern, -1);
                }
            }
        } catch (Exception ignored) {}
    }

    /**
     * تشغيل صوت التنبيه (نغمة نظام مختارة عبر URI أو الصوت الافتراضي المدمج في assets/sounds)
     * مرة واحدة واضحة عبر قناة المنبه (USAGE_ALARM) وبمستوى الصوت المحدد دون العبث بأصوات الهاتف،
     * مع دعم الكتم وتفعيل/إلغاء الاهتزاز بشكل مستقل.
     */
    public static synchronized void playAlertSound(
            Context context,
            boolean isError,
            @Nullable String soundUri,
            float volume,
            boolean muted,
            boolean vibrate
    ) {
        if (vibrate) {
            triggerVibration(context, isError);
        }

        float clampedVolume = Math.max(0.0f, Math.min(1.0f, volume));
        if (muted || clampedVolume <= 0.0f) {
            stopAlertSound();
            return;
        }

        stopAlertSound();

        MediaPlayer mp = null;
        try {
            mp = new MediaPlayer();
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                mp.setAudioAttributes(
                    new AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                );
            } else {
                @SuppressWarnings("deprecation")
                int streamType = AudioManager.STREAM_ALARM;
                mp.setAudioStreamType(streamType);
            }

            boolean sourceSet = false;
            if (soundUri != null && !soundUri.trim().isEmpty()) {
                try {
                    mp.setDataSource(context, Uri.parse(soundUri.trim()));
                    sourceSet = true;
                } catch (Exception e) {
                    android.util.Log.w("HunterFGS", "Failed to load system sound URI, falling back to default asset: " + e.getMessage());
                    mp.reset();
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                        mp.setAudioAttributes(
                            new AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_ALARM)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                .build()
                        );
                    } else {
                        @SuppressWarnings("deprecation")
                        int streamType = AudioManager.STREAM_ALARM;
                        mp.setAudioStreamType(streamType);
                    }
                }
            }

            if (!sourceSet) {
                String assetRelativePath = isError ? "assets/sounds/alert_error.mp3" : "assets/sounds/alert.mp3";
                String lookupKey = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(assetRelativePath);
                AssetFileDescriptor afd = context.getAssets().openFd(lookupKey);
                mp.setDataSource(afd.getFileDescriptor(), afd.getStartOffset(), afd.getLength());
                afd.close();
            }

            mp.setVolume(clampedVolume, clampedVolume);
            mp.prepare();
            mp.setOnCompletionListener(player -> {
                synchronized (HunterForegroundService.class) {
                    if (activeMediaPlayer == player) {
                        activeMediaPlayer = null;
                    }
                }
                try {
                    player.release();
                } catch (Exception ignored) {}
            });
            mp.setOnErrorListener((player, what, extra) -> {
                synchronized (HunterForegroundService.class) {
                    if (activeMediaPlayer == player) {
                        activeMediaPlayer = null;
                    }
                }
                try {
                    player.release();
                } catch (Exception ignored) {}
                return true;
            });
            mp.start();
            activeMediaPlayer = mp;
        } catch (Exception e) {
            android.util.Log.e("HunterFGS", "Error playing alert sound: " + e.getMessage());
            if (mp != null) {
                try {
                    mp.release();
                } catch (Exception ignored) {}
            }
        }
    }

    /**
     * للتوافق مع الاستدعاءات القديمة عند الحاجة.
     */
    public static void playCustomAssetAlertSound(Context context, boolean isError) {
        playAlertSound(context, isError, null, 1.0f, false, false);
    }

    private static PendingIntent createOpenAppPendingIntent(Context context, int requestCode) {
        Intent openIntent = new Intent(context, MainActivity.class);
        openIntent.setAction(Intent.ACTION_MAIN);
        openIntent.addCategory(Intent.CATEGORY_LAUNCHER);
        openIntent.setFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK
                        | Intent.FLAG_ACTIVITY_SINGLE_TOP
                        | Intent.FLAG_ACTIVITY_CLEAR_TOP
                        | Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
        );
        int flags = Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
                ? PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE
                : PendingIntent.FLAG_UPDATE_CURRENT;
        return PendingIntent.getActivity(context, requestCode, openIntent, flags);
    }

    public static Notification buildLiveNotification(Context context, String title, String body, String subText) {
        PendingIntent pendingIntent = createOpenAppPendingIntent(context, 0);

        NotificationCompat.Builder builder = new NotificationCompat.Builder(context, CHANNEL_LIVE_ID)
                .setSmallIcon(R.drawable.ic_notif_live)
                .setColor(0xFF0A224E)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(new NotificationCompat.BigTextStyle().bigText(body).setBigContentTitle(title))
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setCategory(NotificationCompat.CATEGORY_SERVICE)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setContentIntent(pendingIntent);

        if (subText != null && !subText.isEmpty()) {
            builder.setSubText(subText);
        }

        return builder.build();
    }

    public static void showHighPriorityAlertNotification(
            Context context,
            String title,
            String body,
            boolean isError,
            String alertType,
            boolean playSound,
            @Nullable String soundUri,
            float volume,
            boolean muted,
            boolean vibrate
    ) {
        createNotificationChannels(context);
        boolean effectiveIsError = isError || "error".equals(alertType) || "wifi".equals(alertType);
        if (playSound) {
            playAlertSound(context, effectiveIsError, soundUri, volume, muted, vibrate);
        }

        PendingIntent pendingIntent = createOpenAppPendingIntent(context, 1);

        int smallIconRes = R.drawable.ic_notif_success;
        int accentColor = 0xFF00C853; // أخضر للنجاح
        if ("wifi".equals(alertType)) {
            smallIconRes = R.drawable.ic_notif_wifi_alert;
            accentColor = 0xFFFF9100; // برتقالي لتنبيه تغير الشبكة
        } else if (isError || "error".equals(alertType)) {
            smallIconRes = R.drawable.ic_notif_error;
            accentColor = 0xFFD50000; // أحمر للخطأ
        }

        NotificationCompat.Builder builder = new NotificationCompat.Builder(context, CHANNEL_ALERT_ID)
                .setSmallIcon(smallIconRes)
                .setColor(accentColor)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(new NotificationCompat.BigTextStyle().bigText(body).setBigContentTitle(title))
                .setAutoCancel(true)
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setPriority(NotificationCompat.PRIORITY_MAX)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setSilent(true)
                .setContentIntent(pendingIntent);

        NotificationManager nm = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm != null) {
            int alertId = (int) (System.currentTimeMillis() % 100000) + 2000;
            nm.notify(alertId, builder.build());
        }
    }

    public static void maximizeDeviceVolume(Context context) {
        try {
            AudioManager am = (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
            if (am != null) {
                int maxMusic = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
                am.setStreamVolume(AudioManager.STREAM_MUSIC, maxMusic, 0);

                int maxAlarm = am.getStreamMaxVolume(AudioManager.STREAM_ALARM);
                am.setStreamVolume(AudioManager.STREAM_ALARM, maxAlarm, 0);

                int maxNotif = am.getStreamMaxVolume(AudioManager.STREAM_NOTIFICATION);
                am.setStreamVolume(AudioManager.STREAM_NOTIFICATION, maxNotif, 0);
            }
        } catch (Exception ignored) {}
    }
}
