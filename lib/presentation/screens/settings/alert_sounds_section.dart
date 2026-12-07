import 'package:flutter/material.dart';
import 'package:networking/core/constants/app_colors.dart';
import 'package:networking/core/utils/native_bridge.dart';
import 'package:networking/core/utils/sound_helper.dart';
import 'package:networking/data/models/settings_model.dart';

/// قسم إعدادات أصوات التنبيهات والاهتزاز (نجاح الاصطياد + الفشل/الحظر)
class AlertSoundsSection extends StatelessWidget {
  final String successSoundUri;
  final String successSoundName;
  final double successSoundVolume;
  final bool successSoundMuted;
  final bool successVibrationEnabled;
  final void Function(String uri, String name) onSuccessSoundSelected;
  final ValueChanged<double> onSuccessVolumeChanged;
  final ValueChanged<double> onSuccessVolumeChangeEnd;
  final VoidCallback onSuccessMuteToggled;
  final ValueChanged<bool> onSuccessVibrationChanged;

  final String errorSoundUri;
  final String errorSoundName;
  final double errorSoundVolume;
  final bool errorSoundMuted;
  final bool errorVibrationEnabled;
  final void Function(String uri, String name) onErrorSoundSelected;
  final ValueChanged<double> onErrorVolumeChanged;
  final ValueChanged<double> onErrorVolumeChangeEnd;
  final VoidCallback onErrorMuteToggled;
  final ValueChanged<bool> onErrorVibrationChanged;

  const AlertSoundsSection({
    super.key,
    required this.successSoundUri,
    required this.successSoundName,
    required this.successSoundVolume,
    required this.successSoundMuted,
    required this.successVibrationEnabled,
    required this.onSuccessSoundSelected,
    required this.onSuccessVolumeChanged,
    required this.onSuccessVolumeChangeEnd,
    required this.onSuccessMuteToggled,
    required this.onSuccessVibrationChanged,
    required this.errorSoundUri,
    required this.errorSoundName,
    required this.errorSoundVolume,
    required this.errorSoundMuted,
    required this.errorVibrationEnabled,
    required this.onErrorSoundSelected,
    required this.onErrorVolumeChanged,
    required this.onErrorVolumeChangeEnd,
    required this.onErrorMuteToggled,
    required this.onErrorVibrationChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.notifications_active_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'إعدادات أصوات التنبيهات والاهتزاز',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            _buildAlertProfileBox(
              context: context,
              title: 'تنبيه نجاح الاصطياد',
              subtitle: 'يُستخدم عند اصطياد كرت صحيح أو نجاح الاتصال التلقائي',
              icon: Icons.check_circle_outline_rounded,
              accentColor: AppColors.success,
              isError: false,
              soundUri: successSoundUri,
              soundName: successSoundName,
              volume: successSoundVolume,
              muted: successSoundMuted,
              vibrationEnabled: successVibrationEnabled,
              onSoundSelected: onSuccessSoundSelected,
              onVolumeChanged: onSuccessVolumeChanged,
              onVolumeChangeEnd: onSuccessVolumeChangeEnd,
              onMuteToggled: onSuccessMuteToggled,
              onVibrationChanged: onSuccessVibrationChanged,
              onPreview: () {
                SoundHelper.previewAlert(
                  isError: false,
                  soundUri: successSoundUri,
                  volume: successSoundVolume,
                  muted: successSoundMuted,
                  vibrate: successVibrationEnabled,
                );
              },
            ),
            const SizedBox(height: 12),
            _buildAlertProfileBox(
              context: context,
              title: 'تنبيه الفشل أو الحظر',
              subtitle: 'يُستخدم عند تكرار الأخطاء/الحظر أو تغير شبكة الواي فاي',
              icon: Icons.warning_amber_rounded,
              accentColor: AppColors.danger,
              isError: true,
              soundUri: errorSoundUri,
              soundName: errorSoundName,
              volume: errorSoundVolume,
              muted: errorSoundMuted,
              vibrationEnabled: errorVibrationEnabled,
              onSoundSelected: onErrorSoundSelected,
              onVolumeChanged: onErrorVolumeChanged,
              onVolumeChangeEnd: onErrorVolumeChangeEnd,
              onMuteToggled: onErrorMuteToggled,
              onVibrationChanged: onErrorVibrationChanged,
              onPreview: () {
                SoundHelper.previewAlert(
                  isError: true,
                  soundUri: errorSoundUri,
                  volume: errorSoundVolume,
                  muted: errorSoundMuted,
                  vibrate: errorVibrationEnabled,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertProfileBox({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required bool isError,
    required String soundUri,
    required String soundName,
    required double volume,
    required bool muted,
    required bool vibrationEnabled,
    required void Function(String uri, String name) onSoundSelected,
    required ValueChanged<double> onVolumeChanged,
    required ValueChanged<double> onVolumeChangeEnd,
    required VoidCallback onMuteToggled,
    required ValueChanged<bool> onVibrationChanged,
    required VoidCallback onPreview,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectivePercent = muted ? 0 : (volume * 100).round();

    return Material(
      color: accentColor.withValues(alpha: isDark ? 0.08 : 0.04),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: accentColor.withValues(alpha: 0.28),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 18, color: accentColor),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: accentColor,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 10.5,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accentColor,
                    side: BorderSide(color: accentColor.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 17),
                  label: const Text(
                    'معاينة',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: onPreview,
                ),
              ],
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _showSystemSoundPicker(
                context: context,
                title: 'اختيار صوت $title',
                isError: isError,
                currentUri: soundUri,
                currentVolume: volume,
                accentColor: accentColor,
                onSelected: onSoundSelected,
              ),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color:
                        Theme.of(context).dividerColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.music_note_rounded,
                      size: 19,
                      color: accentColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'نغمة التنبيه المختارة',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 10.5,
                              color: Colors.grey,
                            ),
                          ),
                          Text(
                            soundName.trim().isNotEmpty
                                ? soundName
                                : SettingsModel.defaultSoundLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Text(
                      'تغيير',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5,
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_left_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  tooltip: muted ? 'إلغاء الكتم' : 'كتم الصوت',
                  icon: Icon(
                    muted
                        ? Icons.volume_off_rounded
                        : (volume < 0.5
                            ? Icons.volume_down_rounded
                            : Icons.volume_up_rounded),
                    color: muted ? AppColors.danger : accentColor,
                    size: 22,
                  ),
                  onPressed: onMuteToggled,
                ),
                Expanded(
                  child: Slider(
                    value: muted ? 0.0 : volume.clamp(0.0, 1.0),
                    min: 0.0,
                    max: 1.0,
                    divisions: 20,
                    activeColor: muted ? Colors.grey : accentColor,
                    label: muted ? 'مكتوم' : '$effectivePercent%',
                    onChanged: onVolumeChanged,
                    onChangeEnd: onVolumeChangeEnd,
                  ),
                ),
                SizedBox(
                  width: 48,
                  child: Text(
                    muted ? 'مكتوم' : '$effectivePercent%',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: muted ? AppColors.danger : accentColor,
                    ),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              dense: true,
              activeThumbColor: accentColor,
              secondary: Icon(
                Icons.vibration_rounded,
                size: 19,
                color: vibrationEnabled ? accentColor : Colors.grey,
              ),
              title: const Text(
                'تفعيل الاهتزاز عند التنبيه',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              value: vibrationEnabled,
              onChanged: onVibrationChanged,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSystemSoundPicker({
    required BuildContext context,
    required String title,
    required bool isError,
    required String currentUri,
    required double currentVolume,
    required Color accentColor,
    required void Function(String uri, String name) onSelected,
  }) async {
    String selectedUri = currentUri;
    String selectedName =
        currentUri.isEmpty ? SettingsModel.defaultSoundLabel : '';
    String searchQuery = '';

    final soundsFuture = NativeBridge.getSystemNotificationSounds();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        final keyboardInset = MediaQuery.viewInsetsOf(sheetCtx).bottom;
        final navBarInset = MediaQuery.viewPaddingOf(sheetCtx).bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: keyboardInset),
          child: DraggableScrollableSheet(
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            expand: false,
            builder: (ctx, scrollController) {
              return StatefulBuilder(
                builder: (ctx, setSheetState) {
                  return SafeArea(
                    top: false,
                    bottom: true,
                    minimum: EdgeInsets.only(
                      bottom: navBarInset > 0 ? 12 : 16,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              Icon(
                                Icons.library_music_rounded,
                                color: accentColor,
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  title,
                                  style: const TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'إيقاف المعاينة',
                                icon: const Icon(Icons.stop_circle_outlined),
                                onPressed: () => SoundHelper.stop(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            decoration: InputDecoration(
                              hintText: 'ابحث في أصوات النظام...',
                              prefixIcon: const Icon(Icons.search, size: 20),
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onChanged: (val) {
                              setSheetState(() => searchQuery = val.trim());
                            },
                          ),
                          const SizedBox(height: 10),
                          Expanded(
                            child: FutureBuilder<List<Map<String, String>>>(
                              future: soundsFuture,
                              builder: (ctx, snapshot) {
                                final systemSounds = snapshot.data ?? const [];
                                if (selectedName.isEmpty &&
                                    selectedUri.isNotEmpty) {
                                  for (final item in systemSounds) {
                                    if (item['uri'] == selectedUri) {
                                      selectedName = item['title'] ??
                                          SettingsModel.defaultSoundLabel;
                                      break;
                                    }
                                  }
                                }

                                final filteredSounds = searchQuery.isEmpty
                                    ? systemSounds
                                    : systemSounds
                                        .where(
                                          (s) => (s['title'] ?? '')
                                              .toLowerCase()
                                              .contains(
                                                searchQuery.toLowerCase(),
                                              ),
                                        )
                                        .toList();

                                return ListView(
                                  controller: scrollController,
                                  children: [
                                    ListTile(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      selected: selectedUri.isEmpty,
                                      selectedTileColor:
                                          accentColor.withValues(alpha: 0.12),
                                      leading: Icon(
                                        selectedUri.isEmpty
                                            ? Icons.radio_button_checked_rounded
                                            : Icons.radio_button_off_rounded,
                                        color: selectedUri.isEmpty
                                            ? accentColor
                                            : Colors.grey,
                                      ),
                                      title: const Text(
                                        SettingsModel.defaultSoundLabel,
                                        style: TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      subtitle: Text(
                                        isError
                                            ? 'الصوت الحالي المدمج للفشل والحظر (alert_error.mp3)'
                                            : 'الصوت الحالي المدمج لنجاح الاصطياد (alert.mp3)',
                                        style: const TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 10.5,
                                        ),
                                      ),
                                      trailing: Icon(
                                        Icons.volume_up_rounded,
                                        size: 18,
                                        color: accentColor,
                                      ),
                                      onTap: () {
                                        setSheetState(() {
                                          selectedUri = '';
                                          selectedName =
                                              SettingsModel.defaultSoundLabel;
                                        });
                                        SoundHelper.previewAlert(
                                          isError: isError,
                                          soundUri: '',
                                          volume: currentVolume > 0
                                              ? currentVolume
                                              : 1.0,
                                          muted: false,
                                          vibrate: false,
                                        );
                                      },
                                    ),
                                    const Divider(height: 16),
                                    if (snapshot.connectionState ==
                                        ConnectionState.waiting)
                                      const Padding(
                                        padding: EdgeInsets.all(24),
                                        child: Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                      )
                                    else if (filteredSounds.isEmpty)
                                      Padding(
                                        padding: const EdgeInsets.all(20),
                                        child: Text(
                                          systemSounds.isEmpty
                                              ? 'لا تتوفر قائمة أصوات النظام على هذه المنصة؛ يمكنك استخدام الصوت الافتراضي للتطبيق.'
                                              : 'لا توجد نغمات مطابقة للبحث.',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontFamily: 'Cairo',
                                            fontSize: 12,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      )
                                    else
                                      ...filteredSounds.map((sound) {
                                        final uri = sound['uri'] ?? '';
                                        final name =
                                            sound['title'] ?? 'نغمة نظام';
                                        final isSelected = selectedUri == uri;
                                        return ListTile(
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          selected: isSelected,
                                          selectedTileColor: accentColor
                                              .withValues(alpha: 0.12),
                                          leading: Icon(
                                            isSelected
                                                ? Icons
                                                    .radio_button_checked_rounded
                                                : Icons
                                                    .radio_button_off_rounded,
                                            color: isSelected
                                                ? accentColor
                                                : Colors.grey,
                                          ),
                                          title: Text(
                                            name,
                                            style: TextStyle(
                                              fontFamily: 'Cairo',
                                              fontSize: 12.5,
                                              fontWeight: isSelected
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                            ),
                                          ),
                                          trailing: Icon(
                                            Icons.play_arrow_rounded,
                                            size: 19,
                                            color: isSelected
                                                ? accentColor
                                                : Colors.grey,
                                          ),
                                          onTap: () {
                                            setSheetState(() {
                                              selectedUri = uri;
                                              selectedName = name;
                                            });
                                            SoundHelper.previewAlert(
                                              isError: isError,
                                              soundUri: uri,
                                              volume: currentVolume > 0
                                                  ? currentVolume
                                                  : 1.0,
                                              muted: false,
                                              vibrate: false,
                                            );
                                          },
                                        );
                                      }),
                                  ],
                                );
                              },
                            ),
                          ),
                          const Divider(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                  onPressed: () {
                                    SoundHelper.stop();
                                    Navigator.pop(sheetCtx);
                                  },
                                  child: const Text(
                                    'إلغاء',
                                    style: TextStyle(fontFamily: 'Cairo'),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: accentColor,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                  icon:
                                      const Icon(Icons.check_rounded, size: 18),
                                  label: const Text(
                                    'اعتماد النغمة المختارة',
                                    style: TextStyle(
                                      fontFamily: 'Cairo',
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  onPressed: () {
                                    SoundHelper.stop();
                                    final finalName = selectedUri.isEmpty
                                        ? SettingsModel.defaultSoundLabel
                                        : (selectedName.isNotEmpty
                                            ? selectedName
                                            : SettingsModel.defaultSoundLabel);
                                    onSelected(selectedUri, finalName);
                                    Navigator.pop(sheetCtx);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );

    await SoundHelper.stop();
  }
}
