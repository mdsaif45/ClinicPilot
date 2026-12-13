import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/tokens.dart';
import '../../../core/entitlement/entitlement_provider.dart';
import '../../../core/services/app_haptics.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/custom_badge.dart';
import '../../settings/presentation/widgets/upi_payment_sheet.dart';
import '../providers/onboarding_provider.dart';

/// Post-registration plan selection screen shown after completing the onboarding wizard.
/// Doctors can start their 14-day free trial, upgrade via UPI, or skip cleanly to the Free plan.
class OnboardingPlanScreen extends ConsumerStatefulWidget {
  const OnboardingPlanScreen({super.key});

  @override
  ConsumerState<OnboardingPlanScreen> createState() =>
      _OnboardingPlanScreenState();
}

class _OnboardingPlanScreenState extends ConsumerState<OnboardingPlanScreen> {
  int _selectedPlanIndex = 0; // 0 = Annual (Best Value), 1 = Monthly
  bool _isStartingTrial = false;

  Future<void> _handleStartTrial() async {
    AppHaptics.selection();
    setState(() => _isStartingTrial = true);

    await ref
        .read(entitlementControllerProvider.notifier)
        .startTrial(durationDays: 14);

    if (!mounted) return;
    AppHaptics.success();
    context.go('/dashboard');
  }

  Future<void> _handleUpgradeNow() async {
    AppHaptics.selection();
    final planId = _selectedPlanIndex == 0 ? 'annual_pro' : 'monthly_pro';
    final planTitle =
        _selectedPlanIndex == 0 ? 'Annual Pro Plan' : 'Monthly Pro Plan';
    final amount = _selectedPlanIndex == 0 ? 1999.0 : 199.0;

    final success = await UpiPaymentSheet.show(
      context,
      planId: planId,
      planTitle: planTitle,
      amount: amount,
    );

    if (success == true && mounted) {
      context.go('/dashboard');
    }
  }

  void _handleSkipToFree() {
    AppHaptics.selection();
    context.go('/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final doctorName = ref.watch(doctorNameProvider).value ?? 'Doctor';

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.lg,
            vertical: Spacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CustomBadge(
                    label: 'PRACTICE SETUP COMPLETE',
                    color: scheme.primary,
                  ),
                  TextButton(
                    onPressed: _handleSkipToFree,
                    child: Text(
                      'Skip for now',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Spacing.md),

              Text(
                'Welcome, $doctorName!',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Supercharge your clinic with ClinicPilot Pro, or start immediately with the 100% Free Forever plan.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),

              const SizedBox(height: Spacing.lg),

              // Option 1: 14-Day Free Pro Trial Card (Highlighted Hero)
              Container(
                padding: const EdgeInsets.all(Spacing.md),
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
                  border: Border.all(color: scheme.primary, width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.stars_rounded,
                              color: scheme.primary,
                              size: 24,
                            ),
                            const SizedBox(width: Spacing.xs),
                            Text(
                              '14-Day Free Pro Trial',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            borderRadius: Radii.pillAll,
                          ),
                          child: Text(
                            'RECOMMENDED',
                            style: TextStyle(
                              color: scheme.onPrimary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.xs),
                    Text(
                      'Experience everything ClinicPilot offers with zero commitment. No card or payment details needed.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: Spacing.sm),
                    _buildFeaturePill(
                      theme,
                      scheme,
                      'Automatic Daily Cloud Sync (Google Drive)',
                    ),
                    _buildFeaturePill(
                      theme,
                      scheme,
                      'Multi-Clinic Practice Management',
                    ),
                    _buildFeaturePill(
                      theme,
                      scheme,
                      'Practice Intelligence & Growth Heatmaps',
                    ),
                    _buildFeaturePill(
                      theme,
                      scheme,
                      'Branded Rx with Clinic Logo & Signature',
                    ),
                    const SizedBox(height: Spacing.md),
                    AppButton.primary(
                      label: 'Start 14-Day Free Trial',
                      icon: Icons.rocket_launch_outlined,
                      loading: _isStartingTrial,
                      fullWidth: true,
                      onPressed: _isStartingTrial ? null : _handleStartTrial,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: Spacing.xl),

              // Option 2: Direct Pro Upgrade Section
              Text(
                'Or Subscribe Directly to Pro:',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: Spacing.sm),

              Row(
                children: [
                  // Annual Plan
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _selectedPlanIndex = 0),
                      borderRadius: Radii.mdAll,
                      child: Container(
                        padding: const EdgeInsets.all(Spacing.md),
                        decoration: BoxDecoration(
                          color:
                              _selectedPlanIndex == 0
                                  ? scheme.primary.withValues(alpha: 0.08)
                                  : scheme.surfaceContainerLow,
                          borderRadius: Radii.mdAll,
                          border: Border.all(
                            color:
                                _selectedPlanIndex == 0
                                    ? scheme.primary
                                    : scheme.outlineVariant.withValues(
                                      alpha: 0.5,
                                    ),
                            width: _selectedPlanIndex == 0 ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Annual Plan',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.secondary,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'SAVE 17%',
                                    style: TextStyle(
                                      color: scheme.onSecondary,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: Spacing.xs),
                            Text(
                              '₹1,999',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color:
                                    _selectedPlanIndex == 0
                                        ? scheme.primary
                                        : null,
                              ),
                            ),
                            Text(
                              'per year (~₹166/mo)',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  // Monthly Plan
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _selectedPlanIndex = 1),
                      borderRadius: Radii.mdAll,
                      child: Container(
                        padding: const EdgeInsets.all(Spacing.md),
                        decoration: BoxDecoration(
                          color:
                              _selectedPlanIndex == 1
                                  ? scheme.primary.withValues(alpha: 0.08)
                                  : scheme.surfaceContainerLow,
                          borderRadius: Radii.mdAll,
                          border: Border.all(
                            color:
                                _selectedPlanIndex == 1
                                    ? scheme.primary
                                    : scheme.outlineVariant.withValues(
                                      alpha: 0.5,
                                    ),
                            width: _selectedPlanIndex == 1 ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Monthly Plan',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: Spacing.xs),
                            Text(
                              '₹199',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color:
                                    _selectedPlanIndex == 1
                                        ? scheme.primary
                                        : null,
                              ),
                            ),
                            Text(
                              'per month',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: Spacing.md),

              AppButton.outlined(
                label:
                    _selectedPlanIndex == 0
                        ? 'Pay ₹1,999 via UPI (Annual Pro)'
                        : 'Pay ₹199 via UPI (Monthly Pro)',
                icon: Icons.account_balance_wallet_outlined,
                fullWidth: true,
                onPressed: _handleUpgradeNow,
              ),

              const SizedBox(height: Spacing.lg),

              // Doctor Data Guarantee
              AppCard(
                padding: const EdgeInsets.all(Spacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      color: scheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: Spacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Doctor Data Guarantee',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: scheme.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Your clinical records (patients, visits, cases, remedies, and thermal receipts) are 100% Free Forever on this device. ClinicPilot never locks clinical data.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: Spacing.md),

              // Option 3: Continue with Free Plan
              Center(
                child: TextButton(
                  onPressed: _handleSkipToFree,
                  child: const Text('Continue with Free Plan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturePill(ThemeData theme, ColorScheme scheme, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(Icons.check_circle, size: 14, color: scheme.primary),
          const SizedBox(width: Spacing.xs),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
