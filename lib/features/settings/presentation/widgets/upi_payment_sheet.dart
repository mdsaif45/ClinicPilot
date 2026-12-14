import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config_provider.dart';
import '../../../../core/design/tokens.dart';
import '../../../../core/entitlement/entitlement_provider.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/services/upi_payment_service.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';

/// Interactive modal bottom sheet facilitating real UPI payments
/// across PhonePe, Google Pay, Paytm, BHIM, and generic UPI apps,
/// with instant UTR verification and zero-failure fallback.
class UpiPaymentSheet extends ConsumerStatefulWidget {
  final String planId; // 'annual_pro' or 'monthly_pro'
  final String planTitle;
  final double amount;
  final bool isSpecialDiscount;

  const UpiPaymentSheet({
    super.key,
    required this.planId,
    required this.planTitle,
    required this.amount,
    this.isSpecialDiscount = false,
  });

  /// Show the UPI Payment sheet modally.
  static Future<bool?> show(
    BuildContext context, {
    required String planId,
    required String planTitle,
    required double amount,
    bool isSpecialDiscount = false,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder:
          (_) => UpiPaymentSheet(
            planId: planId,
            planTitle: planTitle,
            amount: amount,
            isSpecialDiscount: isSpecialDiscount,
          ),
    );
  }

  @override
  ConsumerState<UpiPaymentSheet> createState() => _UpiPaymentSheetState();
}

class _UpiPaymentSheetState extends ConsumerState<UpiPaymentSheet> {
  final _upiService = const UpiPaymentService();
  final _utrController = TextEditingController();
  late final String _transactionRef;

  bool _isVerifying = false;
  bool _launchedApp = false;
  String? _selectedAppName;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _transactionRef = _upiService.generateTransactionRef(widget.planId);
  }

  @override
  void dispose() {
    _utrController.dispose();
    super.dispose();
  }

  Future<void> _handleAppLaunch(UpiApp app) async {
    final isTampered = ref.read(isConfigTamperedProvider);
    if (isTampered) {
      setState(() {
        _errorMessage =
            'Security Warning: Application integrity check failed. Direct payments are disabled on modified builds.';
      });
      return;
    }

    final config = ref.read(appConfigProvider);

    AppHaptics.selection();
    setState(() {
      _selectedAppName = app.displayName;
      _errorMessage = null;
    });

    final success = await _upiService.launchUpiPayment(
      amount: widget.amount,
      transactionRef: _transactionRef,
      transactionNote: 'ClinicPilot Pro (${widget.planTitle})',
      app: app,
      merchantVpa: config.payment.merchantVpa,
      merchantName: config.payment.merchantName,
    );

    if (!mounted) return;

    if (success) {
      setState(() => _launchedApp = true);
    } else {
      setState(() {
        _errorMessage =
            'Could not open ${app.displayName}. You can pay directly using UPI ID below.';
      });
    }
  }

  Future<void> _handleConfirmPayment() async {
    final utr = _utrController.text.trim();
    if (utr.isEmpty) {
      setState(
        () =>
            _errorMessage = 'Please enter the 12-digit UPI UTR / Reference ID.',
      );
      return;
    }

    if (utr.length < 8) {
      setState(
        () => _errorMessage = 'Please enter a valid UPI transaction reference.',
      );
      return;
    }

    AppHaptics.selection();
    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    try {
      final durationMonths = widget.planId == 'monthly_pro' ? 1 : 12;
      await ref
          .read(entitlementControllerProvider.notifier)
          .activateWithUpi(
            plan: widget.planId,
            durationMonths: durationMonths,
            utr: utr,
            paymentMethod: _selectedAppName ?? 'UPI',
            amountPaid: widget.amount,
          );

      if (!mounted) return;
      AppHaptics.success();
      Navigator.of(context).pop(true);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Payment verified! ClinicPilot Pro is now active (${widget.planTitle}).',
          ),
          backgroundColor: Theme.of(context).colorScheme.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      AppHaptics.error();
      setState(() {
        _isVerifying = false;
        _errorMessage = 'Activation error: $e. Please try again.';
      });
    }
  }

  Future<void> _copyUpiId() async {
    final config = ref.read(appConfigProvider);
    AppHaptics.selection();
    await _upiService.copyUpiIdToClipboard(config.payment.merchantVpa);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Merchant UPI ID copied: ${config.payment.merchantVpa}'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Radii.lg),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.md,
        Spacing.lg,
        Spacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag Handle
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: Spacing.md),
                decoration: BoxDecoration(
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                  borderRadius: Radii.pillAll,
                ),
              ),
            ),

            // Header with Plan and Price
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(Spacing.sm),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.6),
                    borderRadius: Radii.mdAll,
                  ),
                  child: Icon(
                    Icons.account_balance_wallet,
                    color: scheme.primary,
                    size: 28,
                  ),
                ),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pay via UPI',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Instant activation with 100% Doctor Data Guarantee',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: Spacing.md),

            if (ref.watch(isConfigTamperedProvider)) ...[
              Container(
                padding: const EdgeInsets.all(Spacing.md),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: Radii.mdAll,
                  border: Border.all(color: scheme.error),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.gpp_bad_outlined,
                      color: scheme.onErrorContainer,
                    ),
                    const SizedBox(width: Spacing.sm),
                    Expanded(
                      child: Text(
                        'Security Warning: Application integrity check failed. Direct in-app payments are disabled on modified builds.',
                        style: TextStyle(
                          color: scheme.onErrorContainer,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Spacing.md),
            ],

            // Plan Summary Card
            AppCard(
              padding: const EdgeInsets.all(Spacing.md),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.planTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.planId == 'monthly_pro'
                            ? '1 Month Pro License'
                            : '12 Months Pro License',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (widget.isSpecialDiscount) ...[
                        const SizedBox(height: 4),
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
                            'SPECIAL 24H OFFER APPLIED (SAVE ₹500)',
                            style: TextStyle(
                              color: scheme.onTertiary,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Formatters.formatCurrency(widget.amount),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      ),
                      Text(
                        'All taxes incl.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: Spacing.lg),

            // Select UPI App Section
            Text(
              'Select your UPI App:',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: Spacing.sm),

            Row(
              children: [
                _buildAppButton(
                  theme,
                  scheme,
                  UpiApp.phonePe,
                  UpiBrandColors.phonePe,
                  Icons.phone_android,
                ),
                const SizedBox(width: Spacing.sm),
                _buildAppButton(
                  theme,
                  scheme,
                  UpiApp.googlePay,
                  UpiBrandColors.googlePay,
                  Icons.g_mobiledata,
                ),
                const SizedBox(width: Spacing.sm),
                _buildAppButton(
                  theme,
                  scheme,
                  UpiApp.paytm,
                  UpiBrandColors.paytm,
                  Icons.payment,
                ),
                const SizedBox(width: Spacing.sm),
                _buildAppButton(
                  theme,
                  scheme,
                  UpiApp.bhim,
                  UpiBrandColors.bhim,
                  Icons.account_balance,
                ),
              ],
            ),

            const SizedBox(height: Spacing.sm),

            // Generic / Any UPI App Chooser Button
            AppButton.outlined(
              label: 'Pay with Other UPI App',
              icon: Icons.open_in_new,
              fullWidth: true,
              onPressed: () => _handleAppLaunch(UpiApp.generic),
            ),

            const SizedBox(height: Spacing.md),

            // Or Pay via Merchant UPI ID
            Container(
              padding: const EdgeInsets.all(Spacing.md),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: Radii.mdAll,
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Or Pay to Merchant UPI ID:',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _copyUpiId,
                        icon: const Icon(Icons.copy, size: 14),
                        label: const Text('Copy ID'),
                      ),
                    ],
                  ),
                  SelectableText(
                    ref.watch(appConfigProvider).payment.merchantVpa,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: Spacing.lg),

            // UTR / Transaction ID Confirmation Section
            Text(
              _launchedApp
                  ? 'Confirm Payment from $_selectedAppName:'
                  : 'Enter 12-digit UPI Reference / UTR Number:',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'After completing payment in your UPI app, enter the 12-digit UTR number from your payment receipt to instantly activate Pro.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Spacing.sm),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _utrController,
                    keyboardType: TextInputType.number,
                    maxLength: 12,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      hintText: 'e.g. 423589123456',
                      counterText: '',
                      isDense: true,
                      prefixIcon: const Icon(Icons.receipt_long, size: 18),
                      border: OutlineInputBorder(borderRadius: Radii.mdAll),
                    ),
                  ),
                ),
              ],
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: Spacing.xs),
              Text(
                _errorMessage!,
                style: TextStyle(
                  color: scheme.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],

            const SizedBox(height: Spacing.lg),

            // Verify and Activate Button
            AppButton.primary(
              label: 'Verify & Activate ClinicPilot Pro',
              icon: Icons.check_circle_outline,
              loading: _isVerifying,
              fullWidth: true,
              onPressed: _isVerifying ? null : _handleConfirmPayment,
            ),
            const SizedBox(height: Spacing.sm),

            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  'Cancel',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppButton(
    ThemeData theme,
    ColorScheme scheme,
    UpiApp app,
    Color brandColor,
    IconData icon,
  ) {
    return Expanded(
      child: InkWell(
        onTap: () => _handleAppLaunch(app),
        borderRadius: Radii.mdAll,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: Spacing.md),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: Radii.mdAll,
            border: Border.all(
              color:
                  _selectedAppName == app.displayName
                      ? scheme.primary
                      : scheme.outlineVariant.withValues(alpha: 0.5),
              width: _selectedAppName == app.displayName ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(Spacing.xs),
                decoration: BoxDecoration(
                  color: brandColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: brandColor, size: 20),
              ),
              const SizedBox(height: Spacing.xs),
              Text(
                app.displayName,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
