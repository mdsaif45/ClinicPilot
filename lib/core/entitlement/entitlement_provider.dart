import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database_provider.dart';
import 'entitlement_dev_override.dart';
import 'entitlement_model.dart';
import 'entitlement_service.dart';

/// Provider for the singleton [EntitlementService].
final entitlementServiceProvider = Provider<EntitlementService>((ref) {
  return const EntitlementService();
});

/// Reactive stream provider emitting the current [EntitlementState].
final entitlementStreamProvider = StreamProvider<EntitlementState>((ref) {
  final db = ref.watch(databaseProvider);
  final service = ref.watch(entitlementServiceProvider);

  // Read current state and stream reactive updates
  return service.watchEntitlementState(db);
});

/// Periodic 1-second ticker provider for live in-app countdown displays
/// (active trial countdown and 24-hour special offer timer).
final entitlementTickerProvider = StreamProvider<DateTime>((ref) {
  return Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now());
});

/// Quick boolean selector returning true if current user has active Pro privileges.
///
/// Every Pro gate in the app should read this (directly, or via
/// [EntitlementState.isFeatureUnlocked]) rather than re-deriving `isPro`
/// itself, so [forceProInDebug] reliably covers every gate at once.
final isProProvider = Provider<bool>((ref) {
  if (forceProInDebug) return true;
  final state = ref.watch(entitlementStreamProvider).value;
  return state?.isPro ?? false;
});

/// Whether a specific Pro-only [AppFeature] is unlocked for the current user.
///
/// Routes through [isProProvider], so [forceProInDebug] unlocks every
/// feature at once during local development without touching stored
/// subscription state.
final featureUnlockedProvider = Provider.family<bool, AppFeature>((
  ref,
  feature,
) {
  if (ref.watch(isProProvider)) return true;
  final state = ref.watch(entitlementStreamProvider).value;
  return state?.isFeatureUnlocked(feature) ?? false;
});

/// Controller providing entitlement actions (trial start, UPI activation, code redemption, resets).
class EntitlementController extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;

  EntitlementController(this._ref) : super(const AsyncValue.data(null));

  /// Explicitly start a Pro evaluation trial (e.g. from onboarding or locked screen).
  Future<void> startTrial({int durationDays = 14}) async {
    state = const AsyncValue.loading();
    try {
      final db = _ref.read(databaseProvider);
      final service = _ref.read(entitlementServiceProvider);
      await service.startTrial(db, durationDays: durationDays);
      _ref.invalidate(entitlementStreamProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Activate subscription via UPI or manual payment with UTR reference.
  Future<void> activateWithUpi({
    required String plan,
    int durationMonths = 12,
    required String utr,
    String paymentMethod = 'UPI',
    double? amountPaid,
  }) async {
    state = const AsyncValue.loading();
    try {
      final db = _ref.read(databaseProvider);
      final service = _ref.read(entitlementServiceProvider);
      await service.activateSubscription(
        db,
        plan: plan,
        durationMonths: durationMonths,
        utr: utr,
        paymentMethod: paymentMethod,
        amountPaid: amountPaid,
      );
      _ref.invalidate(entitlementStreamProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  /// Redeem an access/voucher code. Returns true if valid and activated.
  Future<bool> redeemCode(String code) async {
    state = const AsyncValue.loading();
    try {
      final db = _ref.read(databaseProvider);
      final service = _ref.read(entitlementServiceProvider);
      final success = await service.redeemAccessCode(db, code);
      _ref.invalidate(entitlementStreamProvider);
      state = const AsyncValue.data(null);
      return success;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  /// Activate a subscription plan directly.
  Future<void> activateSubscription({
    required String plan,
    int durationMonths = 12,
  }) async {
    state = const AsyncValue.loading();
    try {
      final db = _ref.read(databaseProvider);
      final service = _ref.read(entitlementServiceProvider);
      await service.activateSubscription(
        db,
        plan: plan,
        durationMonths: durationMonths,
      );
      _ref.invalidate(entitlementStreamProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Attempt to restore subscription from hardware secure storage or Hive backup.
  Future<bool> restoreSubscription() async {
    state = const AsyncValue.loading();
    try {
      final db = _ref.read(databaseProvider);
      final service = _ref.read(entitlementServiceProvider);
      final restored = await service.restoreSubscription(db);
      _ref.invalidate(entitlementStreamProvider);
      state = const AsyncValue.data(null);
      return restored != null && restored.isPro;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  /// Cancel subscription and revert cleanly to Free tier.
  Future<void> cancelSubscription() async {
    state = const AsyncValue.loading();
    try {
      final db = _ref.read(databaseProvider);
      final service = _ref.read(entitlementServiceProvider);
      await service.cancelSubscription(db);
      _ref.invalidate(entitlementStreamProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Change active subscription billing plan (e.g. Annual <-> Monthly).
  Future<void> changePlan(String newPlan) async {
    state = const AsyncValue.loading();
    try {
      final db = _ref.read(databaseProvider);
      final service = _ref.read(entitlementServiceProvider);
      await service.changePlan(db, newPlan: newPlan);
      _ref.invalidate(entitlementStreamProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Reset to free tier (useful for testing or debugging).
  Future<void> resetForTesting() async {
    state = const AsyncValue.loading();
    try {
      final db = _ref.read(databaseProvider);
      final service = _ref.read(entitlementServiceProvider);
      await service.resetForTesting(db);
      _ref.invalidate(entitlementStreamProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final entitlementControllerProvider =
    StateNotifierProvider<EntitlementController, AsyncValue<void>>((ref) {
      return EntitlementController(ref);
    });
