import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:networking/core/constants/app_colors.dart';
import 'package:networking/presentation/providers/cards_provider.dart';
import 'package:networking/presentation/providers/engine_provider.dart';
import 'package:networking/presentation/providers/settings_provider.dart';
import 'package:networking/presentation/screens/cards/auto_login_queue_view.dart';
import 'package:networking/presentation/screens/cards/hunted_cards_view.dart';
import 'package:networking/presentation/screens/cards/tested_cards_view.dart';

class CardsTab extends StatelessWidget {
  const CardsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final cardsProv = context.watch<CardsProvider>();
    final settingsProv = context.watch<SettingsProvider>();
    final engineProv = context.watch<EngineProvider>();
    final showAutoLoginTab = settingsProv.settings.autoLoginWithHuntedCards;

    return DefaultTabController(
      key: ValueKey<bool>(showAutoLoginTab),
      length: showAutoLoginTab ? 3 : 2,
      child: Column(
        children: [
          Container(
            color: Theme.of(context).cardColor,
            child: TabBar(
              labelColor: AppColors.primary,
              unselectedLabelColor: Colors.grey,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              labelPadding: const EdgeInsets.symmetric(horizontal: 6),
              labelStyle: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
              unselectedLabelStyle: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
              ),
              tabs: [
                _buildTabItem(
                  icon: Icons.card_membership_rounded,
                  title: 'الكروت المصطادة',
                  count: cardsProv.totalCount,
                  color: AppColors.primary,
                ),
                _buildTabItem(
                  icon: Icons.fact_check_outlined,
                  title: 'سجل الكروت المختبرة',
                  count: cardsProv.totalTestedCount,
                  color: AppColors.accent,
                ),
                if (showAutoLoginTab)
                  _buildTabItem(
                    icon: Icons.autorenew_rounded,
                    title: 'أولوية الاتصال التلقائي',
                    count: cardsProv.unusedCount,
                    color: AppColors.success,
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: TabBarView(
              children: [
                HuntedCardsView(
                  cardsProv: cardsProv,
                  settingsProv: settingsProv,
                ),
                TestedCardsView(cardsProv: cardsProv),
                if (showAutoLoginTab)
                  AutoLoginQueueView(
                    cardsProv: cardsProv,
                    settingsProv: settingsProv,
                    engineProv: engineProv,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Tab _buildTabItem({
    required IconData icon,
    required String title,
    required int count,
    required Color color,
  }) {
    return Tab(
      icon: Icon(icon, size: 20),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
