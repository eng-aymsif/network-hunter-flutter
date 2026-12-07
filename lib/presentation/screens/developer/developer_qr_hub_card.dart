import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:networking/core/constants/app_colors.dart';
import 'package:networking/core/constants/app_strings.dart';

/// بطاقة المسح السريع الذكية (QR Code) وحوار التكبير
class DeveloperQrHubCard extends StatelessWidget {
  final int selectedQrIndex;
  final ValueChanged<int> onSelectQrIndex;
  final void Function(String text, String label) onCopyText;

  const DeveloperQrHubCard({
    super.key,
    required this.selectedQrIndex,
    required this.onSelectQrIndex,
    required this.onCopyText,
  });

  static void showQrZoomDialog(BuildContext context, {required int qrIndex}) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.qr_code_2_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      getQrTitle(qrIndex),
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 18),
              const SizedBox(height: 6),
              buildQrVisualWidget(qrIndex, size: 250),
              const SizedBox(height: 14),
              Text(
                getQrSubtitle(qrIndex),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text(
                    'إغلاق المعاينة',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String getQrTitle(int index) {
    switch (index) {
      case 1:
        return 'رمز QR تيليجرام الرسمي (@AYMSIF)';
      case 2:
        return 'رمز QR حساب فيسبوك الرسمي';
      case 3:
        return 'رمز QR المحادثة المباشرة عبر واتساب';
      case 0:
      default:
        return 'رمز QR الشامل لبيانات المطور (All-in-One)';
    }
  }

  static String getQrSubtitle(int index) {
    switch (index) {
      case 1:
        return 'امسح الرمز عبر كاميرا الهاتف أو تطبيق تيليجرام للوصول المباشر إلى @Aymsif';
      case 2:
        return 'امسح الرمز لفتح صفحة المطور على فيسبوك: facebook.com/aymansifq';
      case 3:
        return 'امسح الرمز لبدء محادثة واتساب مباشرة مع المهندس أيمن المقطري';
      case 0:
      default:
        return 'يحتوي على البطاقة الرقمية الكاملة: الاسم، الهاتف، واتساب، تيليجرام (@Aymsif)، وفيسبوك';
    }
  }

  static Widget buildQrVisualWidget(int index, {double size = 215}) {
    if (index == 1) {
      return Container(
        width: size + 24,
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0088CC).withValues(alpha: 0.28),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.all(10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.asset(
            'assets/images/telegram_qr.jpg',
            width: size,
            height: size + 25,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => _buildGeneratedQrCard(
              data: AppStrings.devTelegramUrl,
              badgeText: '@AYMSIF',
              accentColor: const Color(0xFF0088CC),
              icon: Icons.send_rounded,
              size: size,
            ),
          ),
        ),
      );
    }

    switch (index) {
      case 2:
        return _buildGeneratedQrCard(
          data: AppStrings.devFacebookUrl,
          badgeText: 'facebook.com/aymansifq',
          accentColor: const Color(0xFF1877F2),
          icon: Icons.facebook_rounded,
          size: size,
        );
      case 3:
        return _buildGeneratedQrCard(
          data: AppStrings.devWhatsappUrl,
          badgeText: AppStrings.devPhone,
          accentColor: const Color(0xFF25D366),
          icon: Icons.chat_rounded,
          size: size,
        );
      case 0:
      default:
        return _buildGeneratedQrCard(
          data: AppStrings.devQrData,
          badgeText: 'ENG. AYMAN SAIF • @AYMSIF',
          accentColor: const Color(0xFF0A224E),
          icon: Icons.verified_user_rounded,
          size: size,
        );
    }
  }

  static Widget _buildGeneratedQrCard({
    required String data,
    required String badgeText,
    required Color accentColor,
    required IconData icon,
    required double size,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.25),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              QrImageView(
                data: data,
                version: QrVersions.auto,
                size: size,
                backgroundColor: Colors.white,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
                eyeStyle: QrEyeStyle(
                  eyeShape: QrEyeShape.circle,
                  color: accentColor,
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.circle,
                  color: Color(0xFF111827),
                ),
              ),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 6,
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(4),
                child: Container(
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              badgeText,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
                color: accentColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.qr_code_scanner_rounded,
                  color: AppColors.primary,
                  size: 21,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'بطاقة المسح السريع الذكية (QR Code)',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      showQrZoomDialog(context, qrIndex: selectedQrIndex),
                  icon: const Icon(Icons.zoom_in_rounded, size: 18),
                  label: const Text(
                    'تكبير',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildQrChoiceChip(
                    index: 0,
                    label: 'البطاقة الشاملة (كل البيانات)',
                    icon: Icons.badge_rounded,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  _buildQrChoiceChip(
                    index: 1,
                    label: 'تيليجرام @AYMSIF',
                    icon: Icons.send_rounded,
                    color: const Color(0xFF0088CC),
                  ),
                  const SizedBox(width: 6),
                  _buildQrChoiceChip(
                    index: 2,
                    label: 'فيسبوك',
                    icon: Icons.facebook_rounded,
                    color: const Color(0xFF1877F2),
                  ),
                  const SizedBox(width: 6),
                  _buildQrChoiceChip(
                    index: 3,
                    label: 'واتساب',
                    icon: Icons.chat_rounded,
                    color: const Color(0xFF25D366),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () => showQrZoomDialog(context, qrIndex: selectedQrIndex),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: KeyedSubtree(
                  key: ValueKey<int>(selectedQrIndex),
                  child: buildQrVisualWidget(selectedQrIndex, size: 205),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              getQrSubtitle(selectedQrIndex),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : AppColors.primary.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.15),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'البيانات المضمنة في البطاقة الرقمية:',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => onCopyText(
                          'المهندس أيمن محمد سيف المقطري\n'
                          'هاتف/واتساب: ${AppStrings.devPhone}\n'
                          'تيليجرام: ${AppStrings.devTelegramHandle} (${AppStrings.devTelegramUrl})\n'
                          'فيسبوك: ${AppStrings.devFacebookUrl}',
                          'كافة بيانات التواصل',
                        ),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.copy_all_rounded,
                                size: 15,
                                color: AppColors.accent,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'نسخ الكل',
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '• الاسم: المهندس أيمن محمد سيف المقطري\n'
                    '• الهاتف والواتساب: 00967777609160\n'
                    '• تيليجرام: @Aymsif (https://t.me/Aymsif)\n'
                    '• فيسبوك: https://www.facebook.com/aymansifq/',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQrChoiceChip({
    required int index,
    required String label,
    required IconData icon,
    required Color color,
  }) {
    final isSelected = selectedQrIndex == index;
    return ChoiceChip(
      selected: isSelected,
      selectedColor: color.withValues(alpha: 0.18),
      avatar: Icon(
        icon,
        size: 16,
        color: isSelected ? color : Colors.grey,
      ),
      label: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11.5,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? color : null,
        ),
      ),
      side: BorderSide(
        color: isSelected ? color : Colors.grey.withValues(alpha: 0.3),
      ),
      onSelected: (_) => onSelectQrIndex(index),
    );
  }
}
