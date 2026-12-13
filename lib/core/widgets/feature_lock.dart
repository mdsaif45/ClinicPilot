import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/tokens.dart';
import '../entitlement/entitlement_model.dart';
import '../entitlement/entitlement_provider.dart';
import '../services/app_haptics.dart';
import 'app_button.dart';

/// Wraps a Pro-only action so it soft-locks for Free/expired doctors.
///
/// This never hides or disables the surrounding screen — ClinicPilot's
/// entitlement model promises "zero clinical data locks", so the doctor can
/// always see what a Pro feature does. What [guard] intercepts is the
/// *action*: it returns [onUnlocked] unchanged when [feature] is unlocked,
/// or a callback that runs [onLocked] (typically `ProUpgradeSheet.show`)
/// instead. `onLocked` is a caller-supplied callback rather than something
/// this file shows itself, since `core/widgets` cannot import the
/// `features/settings` upgrade sheet without a cyclic dependency.
VoidCallback guardFeature(
  WidgetRef ref, {
  required AppFeature feature,
  required VoidCallback onUnlocked,
  required VoidCallback onLocked,
}) {
  final unlocked = ref.watch(featureUnlockedProvider(feature));
  return unlocked ? onUnlocked : onLocked;
}

/// Full-screen "this is a Pro feature" placeholder leading with "Get Premium Plan to Unlock"
/// as the primary action, while presenting "Start 14-Day Free Trial" as an optional alternative
/// for first-time doctors.
class FeatureLockedView extends ConsumerWidget {
  final AppFeature feature;
  final VoidCallback onUpgrade;

  const FeatureLockedView({
    super.key,
    required this.feature,
    required this.onUpgrade,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final entitlement =
        ref.watch(entitlementStreamProvider).value ?? const EntitlementState();

    final showTrialOption = !entitlement.hasUsedTrial;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Spacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon Header
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.6),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.workspace_premium_outlined,
                  size: 32,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: Spacing.lg),

              // Title
              Text(
                '${feature.displayName} is a Pro feature',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Spacing.xs),

              // Description
              Text(
                feature.description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Spacing.lg),

              // 24-Hour Special Offer Banner (if applicable)
              if (entitlement.isPostTrialOfferActive) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.md,
                    vertical: Spacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.tertiaryContainer.withValues(alpha: 0.7),
                    borderRadius: Radii.mdAll,
                    border: Border.all(color: scheme.tertiary),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.local_offer,
                        size: 16,
                        color: scheme.onTertiaryContainer,
                      ),
                      const SizedBox(width: Spacing.xs),
                      Text(
                        'LIMITED TIME: Annual Pro at ₹1,499 (Save 25%)',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.onTertiaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Spacing.md),
              ],

              // Primary Action: Get Premium Plan
              AppButton.primary(
                label:
                    entitlement.isPostTrialOfferActive
                        ? 'Claim Offer: ₹1,499/year'
                        : 'Upgrade to ClinicPilot Pro',
                icon: Icons.workspace_premium,
                fullWidth: true,
                onPressed: () {
                  AppHaptics.selection();
                  onUpgrade();
                },
              ),

              // Secondary Action: Start 14-Day Free Trial (only if unused)
              if (showTrialOption) ...[
                const SizedBox(height: Spacing.sm),
                AppButton.outlined(
                  label: 'Or Start 14-Day Free Pro Trial',
                  icon: Icons.rocket_launch_outlined,
                  fullWidth: true,
                  onPressed: () async {
                    AppHaptics.selection();
                    await ref
                        .read(entitlementControllerProvider.notifier)
                        .startTrial(durationDays: 14);
                    AppHaptics.success();
                  },
                ),
              ],

              const SizedBox(height: Spacing.lg),

              // Doctor Data Guarantee note
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: Spacing.xs),
                  Flexible(
                    child: Text(
                      'Clinical records are 100% Free Forever.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
