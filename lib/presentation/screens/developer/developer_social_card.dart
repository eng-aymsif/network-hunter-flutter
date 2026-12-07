import 'package:flutter/material.dart';
import 'package:networking/core/constants/app_colors.dart';
import 'package:networking/core/constants/app_strings.dart';

/// بطاقة روابط التواصل الاجتماعي والقنوات الرسمية للمطور
class DeveloperSocialCard extends StatelessWidget {
  final void Function(String text, String label) onCopyText;
  final void Function(
    String urlString, {
    required String fallbackCopyText,
    required String platformName,
  }) onOpenExternalUrl;
  final ValueChanged<int> onShowQrForIndex;

  const DeveloperSocialCard({
    super.key,
    required this.onCopyText,
    required this.onOpenExternalUrl,
    required this.onShowQrForIndex,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.share_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
                SizedBox(width: 8),
                Text(
                  'روابط التواصل الاجتماعي والقنوات الرسمية',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            _buildSocialTile(
              icon: Icons.phone_android_rounded,
              color: const Color(0xFF25D366),
              title: 'رقم الهاتف والواتساب المباشر',
              subtitle: AppStrings.devPhone,
              onCopy: () => onCopyText(AppStrings.devPhone, 'رقم الهاتف'),
              onOpen: () => onOpenExternalUrl(
                AppStrings.devWhatsappUrl,
                fallbackCopyText: AppStrings.devPhone,
                platformName: 'واتساب',
              ),
              onShowQr: () => onShowQrForIndex(3),
            ),
            const Divider(height: 12),
            _buildSocialTile(
              icon: Icons.send_rounded,
              color: const Color(0xFF0088CC),
              title: 'حساب التيليجرام الرسمي (Telegram)',
              subtitle: '${AppStrings.devTelegramHandle}  •  t.me/Aymsif',
              onCopy: () => onCopyText(
                AppStrings.devTelegramHandle,
                'معرف تيليجرام @Aymsif',
              ),
              onOpen: () => onOpenExternalUrl(
                AppStrings.devTelegramUrl,
                fallbackCopyText: AppStrings.devTelegramHandle,
                platformName: 'تيليجرام',
              ),
              onShowQr: () => onShowQrForIndex(1),
            ),
            const Divider(height: 12),
            _buildSocialTile(
              icon: Icons.facebook_rounded,
              color: const Color(0xFF1877F2),
              title: 'صفحة الفيسبوك الرسمية (Facebook)',
              subtitle: AppStrings.devFacebookUrl,
              onCopy: () => onCopyText(AppStrings.devFacebookUrl, 'رابط فيسبوك'),
              onOpen: () => onOpenExternalUrl(
                AppStrings.devFacebookUrl,
                fallbackCopyText: AppStrings.devFacebookUrl,
                platformName: 'فيسبوك',
              ),
              onShowQr: () => onShowQrForIndex(2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSocialTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onCopy,
    required VoidCallback onOpen,
    required VoidCallback onShowQr,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.14),
        child: Icon(icon, color: color, size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontFamily: 'Cairo',
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontFamily: 'Cairo', fontSize: 12),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'عرض رمز QR',
            icon: Icon(Icons.qr_code_rounded, size: 20, color: color),
            onPressed: onShowQr,
          ),
          IconButton(
            tooltip: 'نسخ',
            icon: const Icon(Icons.copy_rounded, size: 19),
            onPressed: onCopy,
          ),
          IconButton(
            tooltip: 'فتح الرابط المباشر',
            icon: Icon(Icons.open_in_new_rounded, color: color, size: 20),
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}
