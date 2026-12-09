package com.example.networking;

import android.Manifest;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.media.RingtoneManager;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.NetworkInfo;
import android.net.NetworkRequest;
import android.net.TransportInfo;
import android.net.Uri;
import android.net.wifi.WifiInfo;
import android.net.wifi.WifiManager;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.provider.Settings;
import android.view.WindowManager;
import androidx.annotation.NonNull;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

public class MainActivity extends FlutterActivity {
    private static final String CHANNEL = "com.example.networking/native";
    private static final int REQUEST_PICK_EXCEL = 4109;
    private static final int REQUEST_PICK_JSON = 4110;
    private MethodChannel methodChannel;
    private MethodChannel.Result pendingExcelPickResult;
    private MethodChannel.Result pendingJsonPickResult;
    private BroadcastReceiver wifiNetworkReceiver;
    private ConnectivityManager.NetworkCallback networkCallback;
    private String lastBroadcastSsid = "";
    private volatile String cachedCallbackSsid = "";

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);
        // إنشاء قنوات الإشعارات فوراً عند إقلاع التطبيق لمنع أي انهيار في أندرويد 8+ وأندرويد 14
        HunterForegroundService.createNotificationChannels(this);
        methodChannel = new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), CHANNEL);
        registerWifiListeners();

        methodChannel.setMethodCallHandler((call, result) -> {
                    switch (call.method) {
                        case "shareText": {
                            String text = call.argument("text");
                            String subject = call.argument("subject");
                            Intent sendIntent = new Intent(Intent.ACTION_SEND);
                            sendIntent.setType("text/plain");
                            sendIntent.putExtra(Intent.EXTRA_TEXT, text);
                            if (subject != null) {
                                sendIntent.putExtra(Intent.EXTRA_SUBJECT, subject);
                            }
                            Intent shareIntent = Intent.createChooser(sendIntent, "مشاركة عبر");
                            startActivity(shareIntent);
                            result.success(true);
                            break;
                        }
                        case "getAppStoragePath": {
                            java.io.File dir = getExternalFilesDir(null);
                            if (dir == null) dir = getFilesDir();
                            result.success(dir.getAbsolutePath());
                            break;
                        }
                        case "shareFile": {
                            String filePath = call.argument("path");
                            String mimeType = call.argument("mimeType");
                            String title = call.argument("title");
                            if (filePath != null) {
                                java.io.File file = new java.io.File(filePath);
                                if (file.exists()) {
                                    Uri contentUri = androidx.core.content.FileProvider.getUriForFile(
                                        this,
                                        getApplicationContext().getPackageName() + ".fileprovider",
                                        file
                                    );
                                    Intent sendIntent = new Intent(Intent.ACTION_SEND);
                                    sendIntent.setType(mimeType != null ? mimeType : "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
                                    sendIntent.putExtra(Intent.EXTRA_STREAM, contentUri);
                                    sendIntent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                                    Intent shareIntent = Intent.createChooser(sendIntent, title != null ? title : "مشاركة ملف");
                                    startActivity(shareIntent);
                                    result.success(true);
                                    break;
                                }
                            }
                            result.success(false);
                            break;
                        }
                        case "setKeepScreenOn": {
                            Boolean enable = call.argument("enable");
                            if (enable != null && enable) {
                                getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                            } else {
                                getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                            }
                            result.success(true);
                            break;
                        }
                        case "checkRoot": {
                            boolean isRoot = isDeviceRooted();
                            result.success(isRoot);
                            break;
                        }
                        case "executeRootMacChange": {
                            String mac = call.argument("mac");
                            Map<String, Object> res = executeRootMacChange(mac);
                            result.success(res);
                            break;
                        }
                        case "reconnectWifi": {
                            boolean ok = reconnectWifi();
                            result.success(ok);
                            break;
                        }
                        case "openWifiSettings": {
                            openWifiSettings();
                            result.success(true);
                            break;
                        }
                        case "requestAppPermissions": {
                            requestAppPermissions();
                            result.success(true);
                            break;
                        }
                        case "checkPermissions": {
                            boolean granted = checkPermissionsGranted();
                            result.success(granted);
                            break;
                        }
                        case "startForegroundService": {
                            String title = call.argument("title");
                            String body = call.argument("body");
                            String subText = call.argument("subText");
                            startHunterForegroundService(title, body, subText);
                            result.success(true);
                            break;
                        }
                        case "updateForegroundNotification": {
                            String title = call.argument("title");
                            String body = call.argument("body");
                            String subText = call.argument("subText");
                            updateHunterForegroundNotification(title, body, subText);
                            result.success(true);
                            break;
                        }
                        case "stopForegroundService": {
                            stopHunterForegroundService();
                            result.success(true);
                            break;
                        }
                        case "showAlertNotification": {
                            String title = call.argument("title");
                            String body = call.argument("body");
                            Boolean isError = call.argument("isError");
                            String alertType = call.argument("alertType");
                            Boolean playSound = call.argument("playSound");
                            String soundUri = call.argument("soundUri");
                            Number volumeNum = call.argument("volume");
                            Boolean muted = call.argument("muted");
                            Boolean vibrate = call.argument("vibrate");
                            float volume = volumeNum != null ? volumeNum.floatValue() : 1.0f;
                            HunterForegroundService.showHighPriorityAlertNotification(
                                getApplicationContext(),
                                title != null ? title : "تنبيه Network Hunter",
                                body != null ? body : "",
                                isError != null && isError,
                                alertType != null ? alertType : ((isError != null && isError) ? "error" : "success"),
                                playSound == null || playSound,
                                soundUri,
                                volume,
                                muted != null && muted,
                                vibrate == null || vibrate
                            );
                            result.success(true);
                            break;
                        }
                        case "getCurrentWifiSsid": {
                            result.success(getCurrentWifiSsid());
                            break;
                        }
                        case "getWifiConnectionInfo": {
                            result.success(getWifiConnectionInfo());
                            break;
                        }
                        case "openLocationSettings": {
                            openLocationSettings();
                            result.success(true);
                            break;
                        }
                        case "getSavedWifiNetworks": {
                            result.success(getSavedWifiNetworks());
                            break;
                        }
                        case "maximizeVolume": {
                            HunterForegroundService.maximizeDeviceVolume(getApplicationContext());
                            result.success(true);
                            break;
                        }
                        case "playCustomAlertSound": {
                            Boolean isError = call.argument("isError");
                            HunterForegroundService.playCustomAssetAlertSound(
                                getApplicationContext(),
                                isError != null && isError
                            );
                            result.success(true);
                            break;
                        }
                        case "playAlertSound": {
                            Boolean isError = call.argument("isError");
                            String soundUri = call.argument("soundUri");
                            Number volumeNum = call.argument("volume");
                            Boolean muted = call.argument("muted");
                            Boolean vibrate = call.argument("vibrate");
                            float volume = volumeNum != null ? volumeNum.floatValue() : 1.0f;
                            HunterForegroundService.playAlertSound(
                                getApplicationContext(),
                                isError != null && isError,
                                soundUri,
                                volume,
                                muted != null && muted,
                                vibrate != null && vibrate
                            );
                            result.success(true);
                            break;
                        }
                        case "stopAlertSound": {
                            HunterForegroundService.stopAlertSound();
                            result.success(true);
                            break;
                        }
                        case "getSystemNotificationSounds": {
                            result.success(getSystemNotificationSounds());
                            break;
                        }
                        case "isIgnoringBatteryOptimizations": {
                            result.success(isIgnoringBatteryOptimizations());
                            break;
                        }
                        case "requestIgnoreBatteryOptimizations": {
                            requestIgnoreBatteryOptimizations();
                            result.success(true);
                            break;
                        }
                        case "checkIsCaptivePortal": {
                            result.success(isCaptivePortalOrUnvalidatedWifi());
                            break;
                        }
                        case "clearWebStorageAndCache": {
                            clearNativeWebStorageAndCache();
                            result.success(true);
                            break;
                        }
                        case "checkStoragePermission": {
                            result.success(checkStoragePermissionGranted());
                            break;
                        }
                        case "requestStoragePermission": {
                            requestStoragePermission();
                            result.success(true);
                            break;
                        }
                        case "saveFileToPublicFolder": {
                            String fileName = call.argument("fileName");
                            byte[] bytes = call.argument("bytes");
                            String mimeType = call.argument("mimeType");
                            Map<String, Object> saveRes = saveFileToPublicFolder(fileName, bytes, mimeType);
                            result.success(saveRes);
                            break;
                        }
                        case "openFile": {
                            String filePath = call.argument("path");
                            String mimeType = call.argument("mimeType");
                            boolean opened = openExternalFile(filePath, mimeType);
                            result.success(opened);
                            break;
                        }
                        case "pickExcelFile": {
                            if (pendingExcelPickResult != null) {
                                Map<String, Object> busy = new HashMap<>();
                                busy.put("success", false);
                                busy.put("error", "يوجد منتقي ملفات مفتوح بالفعل");
                                result.success(busy);
                                break;
                            }
                            pendingExcelPickResult = result;
                            launchExcelFilePicker();
                            break;
                        }
                        case "pickJsonFile": {
                            if (pendingJsonPickResult != null) {
                                Map<String, Object> busy = new HashMap<>();
                                busy.put("success", false);
                                busy.put("error", "يوجد منتقي ملفات مفتوح بالفعل");
                                result.success(busy);
                                break;
                            }
                            pendingJsonPickResult = result;
                            launchJsonFilePicker();
                            break;
                        }
                        case "moveTaskToBack": {
                            boolean moved = moveTaskToBack(true);
                            result.success(moved);
                            break;
                        }
                        default:
                            result.notImplemented();
                            break;
                    }
                });
    }

    private List<Map<String, String>> getSystemNotificationSounds() {
        List<Map<String, String>> sounds = new ArrayList<>();
        RingtoneManager manager = new RingtoneManager(getApplicationContext());
        manager.setType(RingtoneManager.TYPE_NOTIFICATION);
        Cursor cursor = null;
        try {
            cursor = manager.getCursor();
            if (cursor != null) {
                while (cursor.moveToNext()) {
                    String title = cursor.getString(RingtoneManager.TITLE_COLUMN_INDEX);
                    Uri uri = manager.getRingtoneUri(cursor.getPosition());
                    if (uri != null) {
                        Map<String, String> item = new HashMap<>();
                        item.put("title", title != null && !title.trim().isEmpty() ? title.trim() : "نغمة نظام");
                        item.put("uri", uri.toString());
                        sounds.add(item);
                    }
                }
            }
        } catch (Exception e) {
            android.util.Log.e("MainActivity", "Error loading system notification sounds: " + e.getMessage());
        } finally {
            if (cursor != null) {
                try {
                    cursor.close();
                } catch (Exception ignored) {}
            }
        }
        return sounds;
    }

    private void registerWifiListeners() {
        registerWifiBroadcastReceiver();
        registerNetworkCallback();
    }

    private void registerNetworkCallback() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                ConnectivityManager cm = (ConnectivityManager) getSystemService(Context.CONNECTIVITY_SERVICE);
                if (cm != null) {
                    NetworkRequest request = new NetworkRequest.Builder()
                            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
                            .build();
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        networkCallback = new ConnectivityManager.NetworkCallback(
                                ConnectivityManager.NetworkCallback.FLAG_INCLUDE_LOCATION_INFO
                        ) {
                            @Override
                            public void onAvailable(@NonNull Network network) {
                                checkAndNotifySsidChange();
                            }

                            @Override
                            public void onCapabilitiesChanged(@NonNull Network network, @NonNull NetworkCapabilities capabilities) {
                                cacheSsidFromCapabilities(capabilities);
                                checkAndNotifySsidChange();
                                notifyCaptivePortalIfNeeded(capabilities);
                            }

                            @Override
                            public void onLost(@NonNull Network network) {
                                cachedCallbackSsid = "";
                                lastBroadcastSsid = "";
                                checkAndNotifySsidChange();
                            }
                        };
                    } else {
                        networkCallback = new ConnectivityManager.NetworkCallback() {
                            @Override
                            public void onAvailable(@NonNull Network network) {
                                checkAndNotifySsidChange();
                            }

                            @Override
                            public void onCapabilitiesChanged(@NonNull Network network, @NonNull NetworkCapabilities capabilities) {
                                cacheSsidFromCapabilities(capabilities);
                                checkAndNotifySsidChange();
                                notifyCaptivePortalIfNeeded(capabilities);
                            }

                            @Override
                            public void onLost(@NonNull Network network) {
                                cachedCallbackSsid = "";
                                lastBroadcastSsid = "";
                                checkAndNotifySsidChange();
                            }
                        };
                    }
                    cm.registerNetworkCallback(request, networkCallback);
                }
            } catch (Exception ignored) {}
        }
    }

    private void cacheSsidFromCapabilities(@NonNull NetworkCapabilities capabilities) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                TransportInfo transportInfo = capabilities.getTransportInfo();
                if (transportInfo instanceof WifiInfo) {
                    String ssid = cleanSsid(((WifiInfo) transportInfo).getSSID());
                    if (!ssid.isEmpty()) {
                        cachedCallbackSsid = ssid;
                    }
                }
            } catch (Exception ignored) {}
        }
    }

    private void notifyCaptivePortalIfNeeded(@NonNull NetworkCapabilities capabilities) {
        final boolean isCaptive = capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL);
        final boolean isValidated = capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED);
        if (isCaptive || !isValidated) {
            new Handler(Looper.getMainLooper()).postDelayed(() -> {
                if (methodChannel != null) {
                    Map<String, Object> args = new HashMap<>();
                    args.put("ssid", getCurrentWifiSsid());
                    args.put("isCaptive", isCaptive);
                    args.put("isValidated", isValidated);
                    methodChannel.invokeMethod("onCaptivePortalDetected", args);
                }
            }, 500);
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        checkAndNotifySsidChange();
    }

    private void registerWifiBroadcastReceiver() {
        if (wifiNetworkReceiver != null) return;
        wifiNetworkReceiver = new BroadcastReceiver() {
            @Override
            public void onReceive(Context context, Intent intent) {
                checkAndNotifySsidChange();
            }
        };

        IntentFilter filter = new IntentFilter();
        filter.addAction(WifiManager.NETWORK_STATE_CHANGED_ACTION);
        filter.addAction(ConnectivityManager.CONNECTIVITY_ACTION);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(wifiNetworkReceiver, filter, Context.RECEIVER_EXPORTED);
        } else {
            registerReceiver(wifiNetworkReceiver, filter);
        }
    }

    private void checkAndNotifySsidChange() {
        new Handler(Looper.getMainLooper()).postDelayed(() -> {
            String currentSsid = getCurrentWifiSsid();
            if (currentSsid != null && !currentSsid.isEmpty() && !currentSsid.equals("<unknown ssid>")) {
                if (!currentSsid.equals(lastBroadcastSsid)) {
                    lastBroadcastSsid = currentSsid;
                    if (methodChannel != null) {
                        Map<String, Object> args = new HashMap<>();
                        args.put("ssid", currentSsid);
                        methodChannel.invokeMethod("onWifiNetworkChanged", args);
                    }
                }
            } else {
                lastBroadcastSsid = "";
            }
        }, 700);
    }

    private boolean isWifiActuallyConnected() {
        try {
            ConnectivityManager cm = (ConnectivityManager) getSystemService(Context.CONNECTIVITY_SERVICE);
            if (cm != null) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    Network active = cm.getActiveNetwork();
                    if (active != null) {
                        NetworkCapabilities caps = cm.getNetworkCapabilities(active);
                        if (caps != null && caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
                            return true;
                        }
                    }
                    // Also check all networks in case cellular is active while Wi-Fi captive portal is unvalidated
                    Network[] all = cm.getAllNetworks();
                    if (all != null) {
                        for (Network net : all) {
                            NetworkCapabilities caps = cm.getNetworkCapabilities(net);
                            if (caps != null && caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
                                return true;
                            }
                        }
                    }
                } else {
                    @SuppressWarnings("deprecation")
                    NetworkInfo wifiInfo = cm.getNetworkInfo(ConnectivityManager.TYPE_WIFI);
                    if (wifiInfo != null && wifiInfo.isConnected()) {
                        return true;
                    }
                }
            }
        } catch (Exception ignored) {}

        try {
            WifiManager wm = (WifiManager) getApplicationContext().getSystemService(Context.WIFI_SERVICE);
            if (wm != null && wm.isWifiEnabled()) {
                WifiInfo info = wm.getConnectionInfo();
                if (info != null && info.getNetworkId() != -1) {
                    return true;
                }
            }
        } catch (Exception ignored) {}
        return false;
    }

    private boolean hasWifiLocationPermission() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true;
        boolean fine = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            boolean nearby = ContextCompat.checkSelfPermission(this, Manifest.permission.NEARBY_WIFI_DEVICES) == PackageManager.PERMISSION_GRANTED;
            return fine || nearby;
        }
        return fine;
    }

    private boolean isSystemLocationEnabled() {
        try {
            android.location.LocationManager lm = (android.location.LocationManager) getSystemService(Context.LOCATION_SERVICE);
            if (lm == null) return true;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                return lm.isLocationEnabled();
            }
            return lm.isProviderEnabled(android.location.LocationManager.GPS_PROVIDER)
                    || lm.isProviderEnabled(android.location.LocationManager.NETWORK_PROVIDER);
        } catch (Exception ignored) {
            return true;
        }
    }

    private void openLocationSettings() {
        try {
            Intent intent = new Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS);
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(intent);
        } catch (Exception ignored) {}
    }

    private Map<String, Object> getWifiConnectionInfo() {
        Map<String, Object> info = new HashMap<>();
        boolean connected = isWifiActuallyConnected();
        String ssid = connected ? getCurrentWifiSsid() : "";
        info.put("isWifiConnected", connected);
        info.put("ssid", ssid);
        info.put("hasLocationPermission", hasWifiLocationPermission());
        info.put("isLocationEnabled", isSystemLocationEnabled());
        return info;
    }

    private String getCurrentWifiSsid() {
        if (!isWifiActuallyConnected()) {
            cachedCallbackSsid = "";
            return "";
        }

        // 0. Cached unredacted SSID from NetworkCallback(FLAG_INCLUDE_LOCATION_INFO) on Android 12+
        if (cachedCallbackSsid != null && !cachedCallbackSsid.isEmpty()) {
            return cachedCallbackSsid;
        }

        // 1. On Android 10+ (API 29+), get transport info from active network capabilities
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                ConnectivityManager cm = (ConnectivityManager) getSystemService(Context.CONNECTIVITY_SERVICE);
                if (cm != null) {
                    Network activeNetwork = cm.getActiveNetwork();
                    if (activeNetwork != null) {
                        NetworkCapabilities caps = cm.getNetworkCapabilities(activeNetwork);
                        if (caps != null && caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
                            TransportInfo transportInfo = caps.getTransportInfo();
                            if (transportInfo instanceof WifiInfo) {
                                String ssid = cleanSsid(((WifiInfo) transportInfo).getSSID());
                                if (!ssid.isEmpty()) return ssid;
                            }
                        }
                    }
                }
            } catch (Exception ignored) {}
        }

        // 2. Fallback to WifiManager
        try {
            WifiManager wifiManager = (WifiManager) getApplicationContext().getSystemService(Context.WIFI_SERVICE);
            if (wifiManager != null && wifiManager.isWifiEnabled()) {
                WifiInfo info = wifiManager.getConnectionInfo();
                if (info != null) {
                    String ssid = cleanSsid(info.getSSID());
                    if (!ssid.isEmpty()) return ssid;
                }
            }
        } catch (Exception ignored) {}

        return "";
    }

    private List<String> getSavedWifiNetworks() {
        java.util.LinkedHashSet<String> networks = new java.util.LinkedHashSet<>();

        // 1. Currently connected Wi-Fi first
        String current = getCurrentWifiSsid();
        if (!current.isEmpty()) {
            networks.add(current);
        }

        // 2. Legacy configured networks (Android 9 and below)
        try {
            WifiManager wifiManager = (WifiManager) getApplicationContext().getSystemService(Context.WIFI_SERVICE);
            if (wifiManager != null) {
                @SuppressWarnings("deprecation")
                List<android.net.wifi.WifiConfiguration> configured = wifiManager.getConfiguredNetworks();
                if (configured != null) {
                    for (android.net.wifi.WifiConfiguration cfg : configured) {
                        if (cfg != null && cfg.SSID != null) {
                            String cleaned = cleanSsid(cfg.SSID);
                            if (!cleaned.isEmpty()) {
                                networks.add(cleaned);
                            }
                        }
                    }
                }
            }
        } catch (Exception ignored) {}

        // 3. Saved Wi-Fi profiles via Root on Android 10+ (if device is rooted)
        if (isDeviceRooted()) {
            String[] configPaths = new String[] {
                "/data/misc/apexdata/com.android.wifi/WifiConfigStore.xml",
                "/data/misc/wifi/WifiConfigStore.xml",
                "/data/misc/wifi/wpa_supplicant.conf"
            };
            for (String path : configPaths) {
                Process proc = null;
                try {
                    proc = Runtime.getRuntime().exec(new String[] {"su", "-c", "cat " + path});
                    BufferedReader reader = new BufferedReader(new InputStreamReader(proc.getInputStream()));
                    String line;
                    java.util.regex.Pattern xmlSsid = java.util.regex.Pattern.compile("name=\"SSID\"[^>]*>(?:&quot;|\")?([^\"<&]+)(?:&quot;|\")?<");
                    java.util.regex.Pattern confSsid = java.util.regex.Pattern.compile("ssid=\"([^\"]+)\"");
                    while ((line = reader.readLine()) != null) {
                        java.util.regex.Matcher m1 = xmlSsid.matcher(line);
                        if (m1.find()) {
                            String cleaned = cleanSsid(m1.group(1));
                            if (!cleaned.isEmpty()) networks.add(cleaned);
                        } else {
                            java.util.regex.Matcher m2 = confSsid.matcher(line);
                            if (m2.find()) {
                                String cleaned = cleanSsid(m2.group(1));
                                if (!cleaned.isEmpty()) networks.add(cleaned);
                            }
                        }
                    }
                    reader.close();
                    proc.waitFor();
                    if (networks.size() > (current.isEmpty() ? 0 : 1)) {
                        break;
                    }
                } catch (Exception ignored) {
                } finally {
                    if (proc != null) {
                        try { proc.destroy(); } catch (Exception ignored) {}
                    }
                }
            }
        }

        // 4. Nearby Wi-Fi scan results sorted by signal strength (works on Android 10+ with Location permission + GPS)
        try {
            if (hasWifiLocationPermission()) {
                WifiManager wifiManager = (WifiManager) getApplicationContext().getSystemService(Context.WIFI_SERVICE);
                if (wifiManager != null && wifiManager.isWifiEnabled()) {
                    try {
                        @SuppressWarnings("deprecation")
                        boolean started = wifiManager.startScan();
                    } catch (Exception ignored) {}
                    List<android.net.wifi.ScanResult> scanResults = wifiManager.getScanResults();
                    if (scanResults != null) {
                        List<android.net.wifi.ScanResult> sorted = new ArrayList<>(scanResults);
                        java.util.Collections.sort(sorted, (a, b) -> Integer.compare(b.level, a.level));
                        for (android.net.wifi.ScanResult sr : sorted) {
                            if (sr != null && sr.SSID != null) {
                                String cleaned = cleanSsid(sr.SSID);
                                if (!cleaned.isEmpty()) {
                                    networks.add(cleaned);
                                }
                            }
                        }
                    }
                }
            }
        } catch (Exception ignored) {}

        return new ArrayList<>(networks);
    }

    private String cleanSsid(String ssid) {
        if (ssid == null) return "";
        if (ssid.startsWith("\"") && ssid.endsWith("\"") && ssid.length() >= 2) {
            ssid = ssid.substring(1, ssid.length() - 1);
        }
        if (ssid.equals("<unknown ssid>") || ssid.equals("0x") || ssid.trim().isEmpty()) {
            return "";
        }
        return ssid;
    }

    private boolean isCaptivePortalOrUnvalidatedWifi() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                ConnectivityManager cm = (ConnectivityManager) getSystemService(Context.CONNECTIVITY_SERVICE);
                if (cm != null) {
                    Network active = cm.getActiveNetwork();
                    if (active != null) {
                        NetworkCapabilities caps = cm.getNetworkCapabilities(active);
                        if (caps != null && caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
                            if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL)) {
                                return true;
                            }
                            if (!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)) {
                                return true;
                            }
                        }
                    }
                }
            } catch (Exception ignored) {}
        }
        return false;
    }

    private void clearNativeWebStorageAndCache() {
        try {
            android.webkit.CookieManager cookieManager = android.webkit.CookieManager.getInstance();
            if (cookieManager != null) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                    cookieManager.removeAllCookies(null);
                    cookieManager.flush();
                } else {
                    cookieManager.removeAllCookie();
                }
            }
        } catch (Exception ignored) {}

        try {
            android.webkit.WebStorage.getInstance().deleteAllData();
        } catch (Exception ignored) {}

        try {
            java.io.File cacheDir = getCacheDir();
            if (cacheDir != null && cacheDir.isDirectory()) {
                deleteDirRecursive(cacheDir);
            }
        } catch (Exception ignored) {}
    }

    private void deleteDirRecursive(java.io.File dir) {
        if (dir == null || !dir.exists()) return;
        java.io.File[] children = dir.listFiles();
        if (children != null) {
            for (java.io.File child : children) {
                if (child.isDirectory()) {
                    deleteDirRecursive(child);
                }
                try {
                    child.delete();
                } catch (Exception ignored) {}
            }
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, @NonNull String[] permissions, @NonNull int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == 101) {
            checkAndNotifySsidChange();
            if (!isIgnoringBatteryOptimizations()) {
                new Handler(Looper.getMainLooper()).postDelayed(this::requestIgnoreBatteryOptimizations, 600);
            }
        }
    }

    @Override
    protected void onDestroy() {
        if (wifiNetworkReceiver != null) {
            try {
                unregisterReceiver(wifiNetworkReceiver);
            } catch (Exception ignored) {}
            wifiNetworkReceiver = null;
        }
        if (networkCallback != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            try {
                ConnectivityManager cm = (ConnectivityManager) getSystemService(Context.CONNECTIVITY_SERVICE);
                if (cm != null) {
                    cm.unregisterNetworkCallback(networkCallback);
                }
            } catch (Exception ignored) {}
            networkCallback = null;
        }
        if (isFinishing()) {
            stopHunterForegroundService();
        }
        super.onDestroy();
    }

    private void startHunterForegroundService(String title, String body, String subText) {
        try {
            Intent intent = new Intent(this, HunterForegroundService.class);
            intent.setAction(HunterForegroundService.ACTION_START);
            intent.putExtra("title", title);
            intent.putExtra("body", body);
            intent.putExtra("subText", subText);
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                ContextCompat.startForegroundService(this, intent);
            } else {
                startService(intent);
            }
        } catch (Exception ignored) {}
    }

    private void updateHunterForegroundNotification(String title, String body, String subText) {
        try {
            Intent intent = new Intent(this, HunterForegroundService.class);
            intent.setAction(HunterForegroundService.ACTION_UPDATE);
            intent.putExtra("title", title);
            intent.putExtra("body", body);
            intent.putExtra("subText", subText);
            startService(intent);
        } catch (Exception ignored) {}
    }

    private void stopHunterForegroundService() {
        try {
            Intent intent = new Intent(this, HunterForegroundService.class);
            intent.setAction(HunterForegroundService.ACTION_STOP);
            stopService(intent);
        } catch (Exception ignored) {}
    }

    private boolean isIgnoringBatteryOptimizations() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PowerManager pm = (PowerManager) getSystemService(Context.POWER_SERVICE);
            if (pm != null) {
                return pm.isIgnoringBatteryOptimizations(getPackageName());
            }
        }
        return true;
    }

    private void requestIgnoreBatteryOptimizations() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                PowerManager pm = (PowerManager) getSystemService(Context.POWER_SERVICE);
                if (pm != null && !pm.isIgnoringBatteryOptimizations(getPackageName())) {
                    Intent intent = new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS);
                    intent.setData(Uri.parse("package:" + getPackageName()));
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                    startActivity(intent);
                }
            } catch (Exception e) {
                try {
                    Intent intent = new Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS);
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                    startActivity(intent);
                } catch (Exception ignored) {}
            }
        }
    }

    private boolean isDeviceRooted() {
        Process p = null;
        try {
            p = Runtime.getRuntime().exec(new String[]{"su", "-c", "id"});
            BufferedReader reader = new BufferedReader(new InputStreamReader(p.getInputStream()));
            String line = reader.readLine();
            int exitCode = p.waitFor();
            return exitCode == 0 && line != null && line.contains("uid=0");
        } catch (Exception e) {
            return false;
        } finally {
            if (p != null) p.destroy();
        }
    }

    private Map<String, Object> executeRootMacChange(String newMac) {
        Map<String, Object> map = new HashMap<>();
        Process p = null;
        try {
            // تنفيذ أوامر الروت الحقيقية لإعادة ضبط كارت الشبكة وتعيين الماك
            String cmd = "ip link set wlan0 down 2>/dev/null; " +
                         "ip link set wlan0 address " + newMac + " 2>/dev/null; " +
                         "ip link set wlan0 up 2>/dev/null; " +
                         "svc wifi disable; sleep 1; svc wifi enable";
            p = Runtime.getRuntime().exec(new String[]{"su", "-c", cmd});
            int exitCode = p.waitFor();
            map.put("success", exitCode == 0);
            map.put("mac", newMac);
            map.put("method", "root");
            return map;
        } catch (Exception e) {
            map.put("success", false);
            map.put("error", e.getMessage());
            map.put("method", "root");
            return map;
        } finally {
            if (p != null) p.destroy();
        }
    }

    private boolean reconnectWifi() {
        if (isDeviceRooted()) {
            Process p = null;
            try {
                p = Runtime.getRuntime().exec(new String[]{"su", "-c", "svc wifi disable && sleep 1 && svc wifi enable"});
                return p.waitFor() == 0;
            } catch (Exception ignored) {
            } finally {
                if (p != null) p.destroy();
            }
        }

        // محاولة استخدام WifiManager للأجهزة ما دون Android 10 أو التي تسمح بها
        try {
            android.net.wifi.WifiManager wifiManager = (android.net.wifi.WifiManager) getApplicationContext().getSystemService(android.content.Context.WIFI_SERVICE);
            if (wifiManager != null) {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                    @SuppressWarnings("deprecation")
                    boolean disabled = wifiManager.setWifiEnabled(false);
                    try { Thread.sleep(1000); } catch (InterruptedException ignored) {}
                    @SuppressWarnings("deprecation")
                    boolean enabled = wifiManager.setWifiEnabled(true);
                    if (disabled && enabled) {
                        return true;
                    }
                } else {
                    // على أندرويد 10 فما فوق، محاولة إعادة الربط (reassociate / reconnect)
                    @SuppressWarnings("deprecation")
                    boolean disconnected = wifiManager.disconnect();
                    try { Thread.sleep(800); } catch (InterruptedException ignored) {}
                    @SuppressWarnings("deprecation")
                    boolean reconnected = wifiManager.reconnect();
                    if (disconnected || reconnected) {
                        return true;
                    }
                }
            }
        } catch (Exception ignored) {}

        // إذا تعذر ذلك برمجياً، يتم فتح نافذة اللوحة السريعة المباشرة
        openWifiSettings();
        return false;
    }

    private void openWifiSettings() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                Intent panelIntent = new Intent(Settings.Panel.ACTION_WIFI);
                panelIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                startActivity(panelIntent);
            } else {
                Intent intent = new Intent(Settings.ACTION_WIFI_SETTINGS);
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                startActivity(intent);
            }
        } catch (Exception e) {
            Intent intent = new Intent(Settings.ACTION_WIFI_SETTINGS);
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(intent);
        }
    }

    private boolean checkPermissionsGranted() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            boolean loc = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED;
            boolean battery = isIgnoringBatteryOptimizations();
            boolean nearby = true;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                nearby = ContextCompat.checkSelfPermission(this, Manifest.permission.NEARBY_WIFI_DEVICES) == PackageManager.PERMISSION_GRANTED;
                boolean notif = ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED;
                return loc && nearby && notif && battery;
            }
            return loc && battery;
        }
        return true;
    }

    private void requestAppPermissions() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            List<String> perms = new ArrayList<>();
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED) {
                perms.add(Manifest.permission.ACCESS_FINE_LOCATION);
                perms.add(Manifest.permission.ACCESS_COARSE_LOCATION);
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                if (ContextCompat.checkSelfPermission(this, Manifest.permission.NEARBY_WIFI_DEVICES) != PackageManager.PERMISSION_GRANTED) {
                    perms.add(Manifest.permission.NEARBY_WIFI_DEVICES);
                }
                if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                    perms.add(Manifest.permission.POST_NOTIFICATIONS);
                }
            }
            if (Build.VERSION.SDK_INT <= Build.VERSION_CODES.Q) {
                if (ContextCompat.checkSelfPermission(this, Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED) {
                    perms.add(Manifest.permission.WRITE_EXTERNAL_STORAGE);
                    perms.add(Manifest.permission.READ_EXTERNAL_STORAGE);
                }
            }
            if (!perms.isEmpty()) {
                ActivityCompat.requestPermissions(this, perms.toArray(new String[0]), 101);
            } else if (!isIgnoringBatteryOptimizations()) {
                requestIgnoreBatteryOptimizations();
            }
        }
    }

    private boolean checkStoragePermissionGranted() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            return android.os.Environment.isExternalStorageManager();
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            return ContextCompat.checkSelfPermission(this, Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED;
        }
        return true;
    }

    private void requestStoragePermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                Intent intent = new Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION);
                intent.setData(Uri.parse("package:" + getPackageName()));
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                startActivity(intent);
            } catch (Exception e) {
                try {
                    Intent intent = new Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION);
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                    startActivity(intent);
                } catch (Exception ignored) {}
            }
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            ActivityCompat.requestPermissions(
                this,
                new String[]{
                    Manifest.permission.WRITE_EXTERNAL_STORAGE,
                    Manifest.permission.READ_EXTERNAL_STORAGE
                },
                102
            );
        }
    }

    private Map<String, Object> saveFileToPublicFolder(String fileName, byte[] bytes, String mimeType) {
        Map<String, Object> res = new HashMap<>();
        if (fileName == null || bytes == null) {
            res.put("success", false);
            res.put("error", "بيانات الملف غير صالحة");
            return res;
        }

        String effectiveMime = mimeType != null && !mimeType.isEmpty()
            ? mimeType
            : "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";

        // 1. حفظ نسخة في مجلد التطبيق الخارجي لاستخدامها السلس في المشاركة أو الفتح الاحتياطي
        String fallbackSharePath = "";
        try {
            java.io.File appExtDir = getExternalFilesDir(null);
            if (appExtDir == null) appExtDir = getFilesDir();
            java.io.File subDir = new java.io.File(appExtDir, "Network_Hunter");
            if (!subDir.exists()) subDir.mkdirs();
            java.io.File appFile = new java.io.File(subDir, fileName);
            try (java.io.FileOutputStream fos = new java.io.FileOutputStream(appFile)) {
                fos.write(bytes);
                fos.flush();
            }
            fallbackSharePath = appFile.getAbsolutePath();
        } catch (Exception ignored) {}

        // 2. محاولة الحفظ المباشر في المجلد العام داخل تطبيق الملفات: /storage/emulated/0/Download/Network_Hunter
        try {
            java.io.File publicDownloads = android.os.Environment.getExternalStoragePublicDirectory(
                android.os.Environment.DIRECTORY_DOWNLOADS
            );
            java.io.File hunterFolder = new java.io.File(publicDownloads, "Network_Hunter");
            if (!hunterFolder.exists()) {
                hunterFolder.mkdirs();
            }
            java.io.File targetFile = new java.io.File(hunterFolder, fileName);
            try (java.io.FileOutputStream fos = new java.io.FileOutputStream(targetFile)) {
                fos.write(bytes);
                fos.flush();
            }

            // أيضاً إذا كان إذن الوصول الكامل للملفات ممنوحاً، نحفظ نسخة في المجلد الرئيسي /storage/emulated/0/Network_Hunter
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R || android.os.Environment.isExternalStorageManager()) {
                try {
                    java.io.File rootDir = new java.io.File(
                        android.os.Environment.getExternalStorageDirectory(),
                        "Network_Hunter"
                    );
                    if (!rootDir.exists()) rootDir.mkdirs();
                    java.io.File rootFile = new java.io.File(rootDir, fileName);
                    try (java.io.FileOutputStream rfos = new java.io.FileOutputStream(rootFile)) {
                        rfos.write(bytes);
                        rfos.flush();
                    }
                    android.media.MediaScannerConnection.scanFile(
                        getApplicationContext(),
                        new String[]{rootFile.getAbsolutePath()},
                        new String[]{effectiveMime},
                        null
                    );
                } catch (Exception ignored) {}
            }

            android.media.MediaScannerConnection.scanFile(
                getApplicationContext(),
                new String[]{targetFile.getAbsolutePath()},
                new String[]{effectiveMime},
                null
            );

            res.put("success", true);
            res.put("filePath", targetFile.getAbsolutePath());
            res.put("sharePath", !fallbackSharePath.isEmpty() ? fallbackSharePath : targetFile.getAbsolutePath());
            res.put("displayFolder", "الملفات > التنزيلات (Download) > Network_Hunter");
            res.put("fileName", fileName);
            return res;
        } catch (Exception ignored) {}

        // 3. على أندرويد 10+ (API 29+)، الحفظ المضمون عبر MediaStore.Downloads داخل مجلد Download/Network_Hunter
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                android.content.ContentValues values = new android.content.ContentValues();
                values.put(android.provider.MediaStore.MediaColumns.DISPLAY_NAME, fileName);
                values.put(android.provider.MediaStore.MediaColumns.MIME_TYPE, effectiveMime);
                values.put(
                    android.provider.MediaStore.MediaColumns.RELATIVE_PATH,
                    android.os.Environment.DIRECTORY_DOWNLOADS + "/Network_Hunter"
                );

                android.content.ContentResolver resolver = getContentResolver();
                Uri uri = resolver.insert(android.provider.MediaStore.Downloads.EXTERNAL_CONTENT_URI, values);
                if (uri != null) {
                    try (java.io.OutputStream os = resolver.openOutputStream(uri)) {
                        if (os != null) {
                            os.write(bytes);
                            os.flush();
                            res.put("success", true);
                            res.put("filePath", "/storage/emulated/0/Download/Network_Hunter/" + fileName);
                            res.put("sharePath", fallbackSharePath);
                            res.put("displayFolder", "الملفات > التنزيلات (Download) > Network_Hunter");
                            res.put("fileName", fileName);
                            return res;
                        }
                    }
                }
            } catch (Exception ignored) {}
        }

        // 4. الملاذ الاحتياطي الأخير
        if (!fallbackSharePath.isEmpty()) {
            res.put("success", true);
            res.put("filePath", fallbackSharePath);
            res.put("sharePath", fallbackSharePath);
            res.put("displayFolder", "ملفات التطبيق > Network_Hunter");
            res.put("fileName", fileName);
            return res;
        }

        res.put("success", false);
        res.put("error", "تعذر حفظ الملف في الذاكرة");
        return res;
    }

    private boolean openExternalFile(String filePath, String mimeType) {
        if (filePath == null || filePath.isEmpty()) return false;
        try {
            java.io.File file = new java.io.File(filePath);
            if (!file.exists()) return false;
            Uri contentUri = androidx.core.content.FileProvider.getUriForFile(
                this,
                getApplicationContext().getPackageName() + ".fileprovider",
                file
            );
            Intent openIntent = new Intent(Intent.ACTION_VIEW);
            openIntent.setDataAndType(
                contentUri,
                mimeType != null ? mimeType : "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
            );
            openIntent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(Intent.createChooser(openIntent, "فتح ملف الإكسل عبر"));
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    private void launchExcelFilePicker() {
        try {
            Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
            intent.addCategory(Intent.CATEGORY_OPENABLE);
            intent.setType("*/*");
            String[] mimeTypes = new String[] {
                "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                "application/vnd.ms-excel",
                "application/octet-stream"
            };
            intent.putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes);
            startActivityForResult(intent, REQUEST_PICK_EXCEL);
        } catch (Exception e) {
            if (pendingExcelPickResult != null) {
                Map<String, Object> err = new HashMap<>();
                err.put("success", false);
                err.put("error", "تعذر فتح منتقي الملفات: " + e.getMessage());
                pendingExcelPickResult.success(err);
                pendingExcelPickResult = null;
            }
        }
    }

    private void launchJsonFilePicker() {
        try {
            Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
            intent.addCategory(Intent.CATEGORY_OPENABLE);
            intent.setType("*/*");
            String[] mimeTypes = new String[] {
                "application/json",
                "text/plain",
                "application/octet-stream"
            };
            intent.putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes);
            startActivityForResult(intent, REQUEST_PICK_JSON);
        } catch (Exception e) {
            if (pendingJsonPickResult != null) {
                Map<String, Object> err = new HashMap<>();
                err.put("success", false);
                err.put("error", "تعذر فتح منتقي الملفات: " + e.getMessage());
                pendingJsonPickResult.success(err);
                pendingJsonPickResult = null;
            }
        }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        if ((requestCode == REQUEST_PICK_EXCEL && pendingExcelPickResult != null)
                || (requestCode == REQUEST_PICK_JSON && pendingJsonPickResult != null)) {
            MethodChannel.Result callback;
            if (requestCode == REQUEST_PICK_EXCEL) {
                callback = pendingExcelPickResult;
                pendingExcelPickResult = null;
            } else {
                callback = pendingJsonPickResult;
                pendingJsonPickResult = null;
            }

            Map<String, Object> res = new HashMap<>();
            if (resultCode != RESULT_OK || data == null || data.getData() == null) {
                res.put("success", false);
                res.put("cancelled", true);
                callback.success(res);
                return;
            }

            Uri uri = data.getData();
            String fileName = resolveDisplayName(uri);
            try (java.io.InputStream is = getContentResolver().openInputStream(uri);
                 java.io.ByteArrayOutputStream bos = new java.io.ByteArrayOutputStream()) {
                if (is == null) {
                    res.put("success", false);
                    res.put("error", "تعذر قراءة الملف المختار");
                    callback.success(res);
                    return;
                }
                byte[] buffer = new byte[8192];
                int read;
                while ((read = is.read(buffer)) != -1) {
                    bos.write(buffer, 0, read);
                }
                res.put("success", true);
                res.put("fileName", fileName);
                res.put("bytes", bos.toByteArray());
                callback.success(res);
            } catch (Exception e) {
                res.put("success", false);
                res.put("error", "تعذر قراءة محتوى الملف: " + e.getMessage());
                callback.success(res);
            }
            return;
        }
        super.onActivityResult(requestCode, resultCode, data);
    }

    private String resolveDisplayName(Uri uri) {
        String name = "imported.xlsx";
        Cursor cursor = null;
        try {
            cursor = getContentResolver().query(uri, null, null, null, null);
            if (cursor != null && cursor.moveToFirst()) {
                int idx = cursor.getColumnIndex(android.provider.OpenableColumns.DISPLAY_NAME);
                if (idx >= 0) {
                    String found = cursor.getString(idx);
                    if (found != null && !found.trim().isEmpty()) {
                        name = found.trim();
                    }
                }
            }
        } catch (Exception ignored) {
        } finally {
            if (cursor != null) {
                try {
                    cursor.close();
                } catch (Exception ignored) {}
            }
        }
        return name;
    }
}
