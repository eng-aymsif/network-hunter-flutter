import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:networking/core/constants/app_colors.dart';
import 'package:networking/presentation/screens/developer/developer_header_card.dart';
import 'package:networking/presentation/screens/developer/developer_qr_hub_card.dart';
import 'package:networking/presentation/screens/developer/developer_social_card.dart';

class DeveloperTab extends StatefulWidget {
  const DeveloperTab({super.key});

  @override
  State<DeveloperTab> createState() => _DeveloperTabState();
}

class _DeveloperTabState extends State<DeveloperTab>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _headerFade;
  late Animation<Offset> _headerSlide;
  late Animation<double> _card1Fade;
  late Animation<double> _card2Fade;
  late Animation<double> _card3Fade;

  /// 0: QR الشامل لكل البيانات | 1: تيليجرام (@AYMSIF) | 2: فيسبوك | 3: واتساب
  int _selectedQrIndex = 0;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _headerFade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    _headerSlide = Tween<Offset>(
      begin: const Offset(0, -0.15),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOutCubic),
      ),
    );

    _card1Fade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.25, 0.65, curve: Curves.easeOut),
    );
    _card2Fade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.45, 0.85, curve: Curves.easeOut),
    );
    _card3Fade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.65, 1.0, curve: Curves.easeOut),
    );

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _openExternalUrl(
    BuildContext context,
    String urlString, {
    required String fallbackCopyText,
    required String platformName,
  }) async {
    final uri = Uri.parse(urlString);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri);
      }
    } catch (_) {
      if (!context.mounted) return;
      Clipboard.setData(ClipboardData(text: fallbackCopyText));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تعذر فتح $platformName تلقائياً، تم نسخ ($fallbackCopyText) إلى الحافظة 📋',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
        ),
      );
    }
  }

  void _copyText(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'تم نسخ $label إلى الحافظة 📋',
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, outerConstraints) {
        final isWideDesktop = outerConstraints.maxWidth >= 880;

        final socialCard = FadeTransition(
          opacity: _card1Fade,
          child: DeveloperSocialCard(
            onCopyText: (text, label) => _copyText(context, text, label),
            onOpenExternalUrl: (
              url, {
              required fallbackCopyText,
              required platformName,
            }) =>
                _openExternalUrl(
                  context,
                  url,
                  fallbackCopyText: fallbackCopyText,
                  platformName: platformName,
                ),
            onShowQrForIndex: (index) {
              setState(() => _selectedQrIndex = index);
              DeveloperQrHubCard.showQrZoomDialog(context, qrIndex: index);
            },
          ),
        );

        final qrHubCard = FadeTransition(
          opacity: _card2Fade,
          child: DeveloperQrHubCard(
            selectedQrIndex: _selectedQrIndex,
            onSelectQrIndex: (index) =>
                setState(() => _selectedQrIndex = index),
            onCopyText: (text, label) => _copyText(context, text, label),
          ),
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FadeTransition(
                    opacity: _headerFade,
                    child: SlideTransition(
                      position: _headerSlide,
                      child: DeveloperHeaderCard(
                        onOpenExternalUrl: (
                          url, {
                          required fallbackCopyText,
                          required platformName,
                        }) =>
                            _openExternalUrl(
                              context,
                              url,
                              fallbackCopyText: fallbackCopyText,
                              platformName: platformName,
                            ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (isWideDesktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 5, child: socialCard),
                        const SizedBox(width: 16),
                        Expanded(flex: 6, child: qrHubCard),
                      ],
                    )
                  else ...[
                    socialCard,
                    const SizedBox(height: 14),
                    qrHubCard,
                  ],
                  const SizedBox(height: 14),
                  FadeTransition(
                    opacity: _card3Fade,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Column(
                        children: [
                          Text(
                            'Network Voucher Hunter & Auto-Unban • v1.1.0 Pro',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'جميع الحقوق محفوظة © المهندس أيمن محمد سيف المقطري',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
