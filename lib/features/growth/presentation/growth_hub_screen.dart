import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/tokens.dart';
import '../../../core/entitlement/entitlement_model.dart';
import '../../../core/entitlement/entitlement_provider.dart';
import '../../../core/services/app_haptics.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_list_tile.dart';
import '../../../core/widgets/feature_lock.dart';
import '../../../core/widgets/period_selector.dart';
import '../../../core/widgets/pro_badge.dart';
import '../../dashboard/presentation/widgets/clinic_health_score_card.dart';
import '../../settings/presentation/widgets/pro_upgrade_sheet.dart';
import '../providers/growth_provider.dart';
import '../providers/profit_provider.dart';
import '../providers/review_provider.dart';

/// Landing screen for the Growth tab with categorized sections.
class GrowthHubScreen extends ConsumerWidget {
  const GrowthHubScreen({super.key});

  void _showGoogleReviewsSheet(BuildContext context, ReviewStats? reviews) {
    AppHaptics.selection();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = reviews?.totalReviewed ?? 0;
    final thisMonth = reviews?.thisMonthReviewed ?? 0;
    final avgRating = reviews?.averageRating ?? 0.0;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.xl,
              Spacing.sm,
              Spacing.xl,
              Spacing.xxl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.primary,
                      child: const Icon(Icons.star, size: 22),
                    ),
                    const SizedBox(width: Spacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Google Reviews & Reputation',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Patient ratings & Google review conversion',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: _ReviewStatBox(
                        label: 'Total Reviews',
                        value: '$total',
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Expanded(
                      child: _ReviewStatBox(
                        label: 'This Month',
                        value: '$thisMonth',
                        color: scheme.tertiary,
                      ),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Expanded(
                      child: _ReviewStatBox(
                        label: 'Avg. Rating',
                        value:
                            avgRating > 0
                                ? '${avgRating.toStringAsFixed(1)} ★'
                                : '—',
                        color: scheme.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.lg),
                Text(
                  'Tip: Send a review request to happy patients directly from the Patient Profile > WhatsApp quick actions after a successful consultation.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: Spacing.lg),
                AppButton.primary(
                  label: 'Close',
                  fullWidth: true,
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '${hours}h ${minutes}m ${seconds}s';
  }

  Widget _buildGrowthFeatureItem(
    ThemeData theme,
    ColorScheme scheme, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(Spacing.xs),
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.5),
              borderRadius: Radii.smAll,
            ),
            child: Icon(icon, color: scheme.primary, size: 18),
          ),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLockedGrowthView(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final entitlement =
        ref.watch(entitlementStreamProvider).value ?? const EntitlementState();

    if (entitlement.isPostTrialOfferActive) {
      ref.watch(entitlementTickerProvider);
    }

    return ListView(
      padding: const EdgeInsets.all(Spacing.lg),
      children: [
        Container(
          padding: const EdgeInsets.all(Spacing.lg),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                scheme.primaryContainer.withValues(alpha: 0.5),
                scheme.surfaceContainerLow,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: Radii.lgAll,
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(Spacing.md),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.insights_rounded,
                  color: scheme.onPrimary,
                  size: 36,
                ),
              ),
              const SizedBox(height: Spacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Growth Intelligence Suite',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: Spacing.xs),
                  const ProBadge(),
                ],
              ),
              const SizedBox(height: Spacing.xs),
              Text(
                'Clinical analytics, OPD rush patterns, financial intelligence, and patient retention are part of ClinicPilot Pro.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Spacing.md),

              if (entitlement.isPostTrialOfferActive) ...[
                Container(
                  padding: const EdgeInsets.all(Spacing.md),
                  decoration: BoxDecoration(
                    color: scheme.tertiaryContainer.withValues(alpha: 0.8),
                    borderRadius: Radii.mdAll,
                    border: Border.all(color: scheme.tertiary),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.local_offer,
                            size: 16,
                            color: scheme.onTertiaryContainer,
                          ),
                          const SizedBox(width: Spacing.xs),
                          Text(
                            'SPECIAL 24-HOUR POST-TRIAL OFFER',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: scheme.onTertiaryContainer,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Spacing.xs),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '₹1,999',
                            style: TextStyle(
                              decoration: TextDecoration.lineThrough,
                              color: scheme.onTertiaryContainer.withValues(
                                alpha: 0.6,
                              ),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: Spacing.sm),
                          Text(
                            '₹1,499 / year',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: scheme.onTertiaryContainer,
                            ),
                          ),
                          const SizedBox(width: Spacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.tertiary,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'SAVE 25%',
                              style: TextStyle(
                                color: scheme.onTertiary,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        'Offer ends in: ${_formatDuration(entitlement.postTrialOfferRemaining)}',
                        style: TextStyle(
                          color: scheme.onTertiaryContainer,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Spacing.md),
              ],

              if (!entitlement.hasUsedTrial) ...[
                AppButton.primary(
                  label: 'Start 14-Day Free Pro Trial',
                  icon: Icons.rocket_launch_outlined,
                  fullWidth: true,
                  onPressed: () async {
                    AppHaptics.selection();
                    await ref
                        .read(entitlementControllerProvider.notifier)
                        .startTrial(durationDays: 14);
                  },
                ),
                const SizedBox(height: Spacing.xs),
                AppButton.text(
                  label: 'Upgrade to Pro Now',
                  fullWidth: true,
                  onPressed: () => ProUpgradeSheet.show(context),
                ),
              ] else ...[
                AppButton.primary(
                  label:
                      entitlement.isPostTrialOfferActive
                          ? 'Claim Offer: ₹1,499/year'
                          : 'Upgrade to ClinicPilot Pro',
                  icon: Icons.workspace_premium,
                  fullWidth: true,
                  onPressed: () => ProUpgradeSheet.show(context),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: Spacing.lg),

        Text(
          'Included in the Growth Suite:',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: Spacing.sm),

        _buildGrowthFeatureItem(
          theme,
          scheme,
          icon: Icons.insights_outlined,
          title: 'Practice Activity & Rush Heatmap',
          subtitle:
              'Discover your busiest OPD hours, optimize clinic timings, and track weekly goals.',
        ),
        _buildGrowthFeatureItem(
          theme,
          scheme,
          icon: Icons.medical_services_outlined,
          title: 'Disease & Clinical Analytics',
          subtitle:
              'Track clinical conditions, patient retention rates, and revenue per condition.',
        ),
        _buildGrowthFeatureItem(
          theme,
          scheme,
          icon: Icons.account_balance_wallet_outlined,
          title: 'Profit & Practice Tax Intelligence',
          subtitle:
              'Detailed income and expense trends, GST calculations, and net profit margins.',
        ),
        _buildGrowthFeatureItem(
          theme,
          scheme,
          icon: Icons.compare_arrows,
          title: 'Multi-Clinic Benchmarking',
          subtitle:
              'Compare patient volume, footfall, and revenue across multiple clinic branches.',
        ),
        _buildGrowthFeatureItem(
          theme,
          scheme,
          icon: Icons.campaign_outlined,
          title: 'Camp & Outreach Tracker',
          subtitle:
              'Monitor free medical health camps and conversion into regular clinic patients.',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPro = ref.watch(isProProvider);
    if (!isPro) {
      return _buildLockedGrowthView(context, ref);
    }

    final growth = ref.watch(growthAnalyticsProvider).value;
    final profit = ref.watch(profitSummaryProvider).value;
    final reviews = ref.watch(reviewStatsProvider).value;

    final reviewCount = reviews?.totalReviewed ?? 0;
    final avgRating = reviews?.averageRating ?? 0.0;

    return ListView(
      // Standard top padding so first card never touches upper screen boundary
      padding: const EdgeInsets.fromLTRB(0, Spacing.md, 0, Spacing.xxl),
      children: [
        const PeriodSelector(),
        SettingsGroup(
          title: 'Practice Performance',
          children: [
            _GrowthHubTile(
              icon: Icons.trending_up,
              title: 'Growth Overview',
              subtitle: 'New and repeat patients, trend, quick stats',
              trailing:
                  growth == null ? null : '${growth.totalNewPatients} new',
              onTap: () => context.push('/growth/overview'),
            ),
            _GrowthHubTile(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Profit Summary',
              subtitle: 'Income, expenses, profit trend, best day',
              trailing:
                  profit == null
                      ? null
                      : Formatters.formatCurrency(profit.netProfit),
              locked:
                  !ref.watch(featureUnlockedProvider(AppFeature.taxAnalytics)),
              onTap: guardFeature(
                ref,
                feature: AppFeature.taxAnalytics,
                onUnlocked: () => context.push('/growth/profit'),
                onLocked: () => ProUpgradeSheet.show(context),
              ),
            ),
            _GrowthHubTile(
              icon: Icons.compare_arrows,
              title: 'Clinic Comparison',
              subtitle: 'Revenue, profit and patients per clinic',
              locked:
                  !ref.watch(
                    featureUnlockedProvider(AppFeature.multiClinicComparison),
                  ),
              onTap: guardFeature(
                ref,
                feature: AppFeature.multiClinicComparison,
                onUnlocked: () => context.push('/comparison'),
                onLocked: () => ProUpgradeSheet.show(context),
              ),
            ),
            _GrowthHubTile(
              icon: Icons.insights_outlined,
              title: 'Practice Activity',
              subtitle:
                  'Hourly OPD rush, weekly targets & monthly bubble heatmap',
              onTap: () => context.push('/growth/activity'),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Clinical Insights',
          children: [
            _GrowthHubTile(
              icon: Icons.medical_services_outlined,
              title: 'Disease Analytics',
              subtitle:
                  'Revenue per condition, patient volume and repeat retention',
              onTap: () => context.push('/growth/diseases'),
            ),
            _GrowthHubTile(
              icon: Icons.auto_stories_outlined,
              title: 'Practice Journal',
              subtitle:
                  'Chronological consultations, pharmacy invoices & receipts',
              onTap: () => context.push('/growth/journal'),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Patient Acquisition & Reputation',
          children: [
            _GrowthHubTile(
              icon: Icons.star_outline,
              title: 'Google Reviews & Reputation',
              subtitle:
                  'Track positive patient reviews and 5-star Google rating',
              trailing:
                  reviewCount > 0
                      ? '$reviewCount reviews • ${avgRating.toStringAsFixed(1)} ★'
                      : 'View stats',
              onTap: () => _showGoogleReviewsSheet(context, reviews),
            ),
            _GrowthHubTile(
              icon: Icons.share_outlined,
              title: 'Referral Source',
              subtitle: 'Where patients come from, and what each is worth',
              onTap: () => context.push('/growth/referral'),
            ),
            _GrowthHubTile(
              icon: Icons.store_outlined,
              title: 'Referral Partner CRM',
              subtitle:
                  'Pharmacies, labs, physios & local healthcare partner outreach',
              onTap: () => context.push('/growth/referral-crm'),
            ),
            _GrowthHubTile(
              icon: Icons.campaign_outlined,
              title: 'Camp Manager & ROI',
              subtitle:
                  'Free camp tracking, costs and patient follow-up revenue ROI',
              onTap: () => context.push('/growth/camps'),
            ),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        const ClinicHealthScoreCard(),
      ],
    );
  }
}

class _ReviewStatBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ReviewStatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: Radii.mdAll,
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Spacing.xs),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _GrowthHubTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? trailing;
  final bool locked;
  final VoidCallback onTap;

  const _GrowthHubTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.locked = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: Spacing.sm + 2,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.6),
                borderRadius: Radii.smAll,
              ),
              child: Icon(icon, color: scheme.primary, size: 20),
            ),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (locked) ...[
              const SizedBox(width: Spacing.sm),
              const ProBadge(compact: true),
            ] else if (trailing != null) ...[
              const SizedBox(width: Spacing.sm),
              Text(
                trailing!,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
            ],
            const SizedBox(width: Spacing.xs),
            Icon(
              Icons.chevron_right,
              size: 20,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}
